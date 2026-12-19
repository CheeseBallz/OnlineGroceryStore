const fs = require("fs");
const http = require("http");
const path = require("path");
const { cert, initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");

const ORDER_CHANNEL_ID = "grocery_orders";
const ORDER_ICON = "ic_stat_notifications";
const INVALID_TOKEN_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
  "messaging/invalid-argument",
]);

function loadCredential() {
  // 1) Raw JSON string (convenient on hosts like Render or Railway).
  const rawJson = process.env.FIREBASE_SERVICE_ACCOUNT_JSON;
  if (rawJson && rawJson.trim().length > 0) {
    return cert(JSON.parse(rawJson));
  }

  // 2) Explicit file path via GOOGLE_APPLICATION_CREDENTIALS, or local default.
  const candidates = [
    process.env.GOOGLE_APPLICATION_CREDENTIALS,
    path.join(__dirname, "service-account.json"),
  ].filter(Boolean);

  for (const filePath of candidates) {
    if (fs.existsSync(filePath)) {
      const parsed = JSON.parse(fs.readFileSync(filePath, "utf8"));
      return cert(parsed);
    }
  }

  throw new Error(
    "No Firebase service account key found. Save it as " +
      "functions/service-account.json, or set GOOGLE_APPLICATION_CREDENTIALS " +
      "or FIREBASE_SERVICE_ACCOUNT_JSON.",
  );
}

function responseErrorCode(response) {
  const error = response && response.error;
  if (!error) {
    return null;
  }
  return error.code || (error.errorInfo && error.errorInfo.code) || null;
}

async function notifyCustomer(db, messaging, orderId, order) {
  const customerUid = order.uid;
  if (typeof customerUid !== "string" || customerUid.length === 0) {
    console.warn(`[skip] Order ${orderId} has no customer uid.`);
    return;
  }

  const devicesSnapshot = await db
    .collection("users")
    .doc(customerUid)
    .collection("devices")
    .get();

  if (devicesSnapshot.empty) {
    console.log(`[skip] No registered devices for customer ${customerUid}.`);
    return;
  }

  const riderName =
    typeof order.riderName === "string" && order.riderName.trim().length > 0
      ? order.riderName.trim()
      : "A rider";
  const trackingId =
    typeof order.trackingId === "string" ? order.trackingId.trim() : "";
  const title = "Rider accepted your order";
  const body = trackingId
    ? `${riderName} accepted order ${trackingId} and is on the way to the store.`
    : `${riderName} accepted your order and is on the way to the store.`;

  const devices = devicesSnapshot.docs
    .map((doc) => ({ doc, token: doc.id }))
    .filter((device) => typeof device.token === "string" && device.token.length > 0);

  let successCount = 0;
  let failureCount = 0;

  // FCM multicast accepts at most 500 tokens per request.
  for (let start = 0; start < devices.length; start += 500) {
    const batch = devices.slice(start, start + 500);
    const response = await messaging.sendEachForMulticast({
      tokens: batch.map((device) => device.token),
      notification: { title, body },
      data: {
        orderId,
        type: "order_assigned",
      },
      android: {
        priority: "high",
        notification: {
          channelId: ORDER_CHANNEL_ID,
          icon: ORDER_ICON,
          sound: "default",
        },
      },
      apns: {
        payload: {
          aps: {
            sound: "default",
          },
        },
      },
    });

    successCount += response.successCount;
    failureCount += response.failureCount;

    const staleDeletes = [];
    response.responses.forEach((sendResponse, index) => {
      if (sendResponse.success) {
        return;
      }
      const code = responseErrorCode(sendResponse);
      console.warn(`[warn] FCM send failed for ${orderId}: ${code}`);
      if (INVALID_TOKEN_CODES.has(code)) {
        staleDeletes.push(
          batch[index].doc.ref.delete().catch((err) => {
            console.warn("[warn] Could not delete stale device token:", err);
          }),
        );
      }
    });
    if (staleDeletes.length > 0) {
      await Promise.all(staleDeletes);
    }
  }

  console.log(
    `[sent] Order ${orderId} -> ${customerUid} (ok=${successCount}, failed=${failureCount})`,
  );
}

function main() {
  initializeApp({ credential: loadCredential() });
  const db = getFirestore();
  const messaging = getMessaging();

  // Track last known state per order so startup never sends duplicate pushes.
  const seen = new Map();
  let initialized = false;

  console.log("Watching Firestore orders for rider assignments...");
  const unsubscribe = db.collection("orders").onSnapshot(
    (snapshot) => {
      if (!initialized) {
        snapshot.docs.forEach((doc) => {
          const data = doc.data();
          seen.set(doc.id, {
            status: data.status || null,
            riderId: data.riderId || null,
          });
        });
        initialized = true;
        console.log(`Ready (tracking ${seen.size} existing orders).`);
        return;
      }

      for (const change of snapshot.docChanges()) {
        const orderId = change.doc.id;
        if (change.type === "removed") {
          seen.delete(orderId);
          continue;
        }

        const after = change.doc.data();
        const before = seen.get(orderId);
        seen.set(orderId, {
          status: after.status || null,
          riderId: after.riderId || null,
        });

        const isNowAssigned =
          after.status === "assigned" &&
          typeof after.riderId === "string" &&
          after.riderId.length > 0;
        const alreadyAssignedToSameRider =
          before &&
          before.status === "assigned" &&
          before.riderId === after.riderId;

        if (!isNowAssigned || alreadyAssignedToSameRider) {
          continue;
        }

        notifyCustomer(db, messaging, orderId, after).catch((error) => {
          console.error(`[error] Failed to notify for ${orderId}:`, error);
        });
      }
    },
    (error) => {
      console.error("[error] Firestore listener failed:", error);
      process.exitCode = 1;
    },
  );

  // Free web-service hosts (like Render) expect an HTTP server bound to PORT.
  let healthServer = null;
  const port = Number(process.env.PORT);
  if (Number.isInteger(port) && port > 0) {
    healthServer = http.createServer((req, res) => {
      if (req.url === "/" || req.url === "/health") {
        res.writeHead(200, { "Content-Type": "application/json" });
        res.end(
          JSON.stringify({
            ok: true,
            initialized,
            tracking: seen.size,
          }),
        );
        return;
      }
      res.writeHead(404);
      res.end("Not found");
    });
    healthServer.listen(port, "0.0.0.0", () => {
      console.log(`Health endpoint listening on port ${port}`);
    });
  }

  const shutdown = () => {
    console.log("Stopping order watcher...");
    unsubscribe();
    if (healthServer) {
      healthServer.close(() => process.exit(0));
      return;
    }
    process.exit(0);
  };
  process.on("SIGINT", shutdown);
  process.on("SIGTERM", shutdown);
}

main();
