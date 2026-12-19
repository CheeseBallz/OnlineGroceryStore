const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");
const { onDocumentUpdated } = require("firebase-functions/v2/firestore");
const logger = require("firebase-functions/logger");

initializeApp();

const ORDER_CHANNEL_ID = "grocery_orders";
const INVALID_TOKEN_CODES = new Set([
  "messaging/registration-token-not-registered",
  "messaging/invalid-registration-token",
  "messaging/invalid-argument",
]);

function responseErrorCode(response) {
  const error = response && response.error;
  if (!error) {
    return null;
  }
  return error.code || (error.errorInfo && error.errorInfo.code) || null;
}

/**
 * Sends an FCM push to every registered device of the customer when a rider
 * accepts their order (`status` becomes `assigned` with a `riderId`).
 *
 * Device tokens live at users/{customerUid}/devices/{fcmToken}. Invalid or
 * unregistered tokens returned by FCM are pruned automatically.
 */
exports.notifyCustomerOnOrderAssigned = onDocumentUpdated(
  "orders/{orderId}",
  async (event) => {
    const before = event.data && event.data.before && event.data.before.data();
    const after = event.data && event.data.after && event.data.after.data();
    if (!before || !after) {
      return;
    }

    // Only notify when the order enters the assigned state or its rider changes
    // while assigned. Unrelated edits (for example delivery status updates)
    // must not send a duplicate "accepted" push.
    if (after.status !== "assigned" || !after.riderId) {
      return;
    }
    if (before.status === "assigned" && before.riderId === after.riderId) {
      return;
    }

    const customerUid = after.uid;
    if (typeof customerUid !== "string" || customerUid.length === 0) {
      logger.warn("Order became assigned without a customer uid", {
        orderId: event.params.orderId,
      });
      return;
    }

    const db = getFirestore();
    const devicesSnapshot = await db
      .collection("users")
      .doc(customerUid)
      .collection("devices")
      .get();

    if (devicesSnapshot.empty) {
      logger.info("No registered devices for customer", {
        orderId: event.params.orderId,
        customerUid,
      });
      return;
    }

    const riderName =
      typeof after.riderName === "string" && after.riderName.trim().length > 0
        ? after.riderName.trim()
        : "A rider";
    const trackingId =
      typeof after.trackingId === "string" ? after.trackingId.trim() : "";
    const title = "Rider accepted your order";
    const body = trackingId
      ? `${riderName} accepted order ${trackingId} and is on the way to the store.`
      : `${riderName} accepted your order and is on the way to the store.`;

    const devices = devicesSnapshot.docs
      .map((doc) => ({ doc, token: doc.id }))
      .filter((device) => typeof device.token === "string" && device.token.length > 0);

    const messaging = getMessaging();
    let successCount = 0;
    let failureCount = 0;

    // FCM multicast accepts at most 500 tokens per request.
    for (let start = 0; start < devices.length; start += 500) {
      const batch = devices.slice(start, start + 500);
      const response = await messaging.sendEachForMulticast({
        tokens: batch.map((device) => device.token),
        notification: { title, body },
        data: {
          orderId: event.params.orderId,
          type: "order_assigned",
        },
        android: {
          priority: "high",
          notification: {
            channelId: ORDER_CHANNEL_ID,
            icon: "ic_stat_notifications",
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
        logger.warn("FCM send failed", {
          orderId: event.params.orderId,
          code,
        });
        if (INVALID_TOKEN_CODES.has(code)) {
          staleDeletes.push(batch[index].doc.ref.delete());
        }
      });
      if (staleDeletes.length > 0) {
        await Promise.all(
          staleDeletes.map((deletion) =>
            deletion.catch((error) =>
              logger.warn("Could not delete stale device token", { error }),
            ),
          ),
        );
      }
    }

    logger.info("Order accepted notifications sent", {
      orderId: event.params.orderId,
      customerUid,
      successCount,
      failureCount,
    });
  },
);
