<div align="center">
  <img src="assets/branding/logo.png" alt="Grocery Store logo" width="132" />

  <h1>Grocery Store</h1>

  <p><strong>Fresh groceries, delivered with care.</strong></p>

  <p>A full-stack grocery delivery app for Android with dedicated experiences<br />for customers, store admins, and delivery riders.</p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&amp;logo=flutter&amp;logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Dart-3.x-0175C2?style=flat-square&amp;logo=dart&amp;logoColor=white" alt="Dart" />
    <img src="https://img.shields.io/badge/Firebase-Backend-FFCA28?style=flat-square&amp;logo=firebase&amp;logoColor=black" alt="Firebase" />
    <img src="https://img.shields.io/badge/Provider-State%20Management-6E56CF?style=flat-square" alt="Provider" />
    <img src="https://img.shields.io/badge/Platform-Android-3DDC84?style=flat-square&amp;logo=android&amp;logoColor=white" alt="Android" />
  </p>
</div>

---

## Overview

**Grocery Store** brings the complete grocery delivery workflow into one real-time app. Customers shop a live catalog, choose their delivery location on a map, and place Cash on Delivery orders. Admins manage products, riders, orders, complaints, and store analytics. Riders go online, claim available orders, and complete deliveries from a focused mobile workspace.

> **Cash on Delivery** · **Real-time updates** · **Map-based delivery** · **Three role-based dashboards**

## Features

### Customer

- Browse a live product catalog with search, category styling, and live availability.
- Add products to a smart cart that merges duplicates and calculates quantities and totals automatically.
- Check out in three steps with a map picker, current location, saved addresses, and an itemized bill.
- Place Cash on Delivery orders and track their status and assigned rider in real time.
- Submit support complaints and review past tickets from the Support tab.

### Admin

- Monitor pending rider applications, unassigned orders, unresolved complaints, and active riders from live overview tiles.
- Manage the catalog: add, edit, hide, or delete products (past orders retain saved snapshots, and empty categories disappear automatically), search, filter by visibility, and organize products into collapsible category groups.
- Review rider applications, approve or reject riders, enable or disable accounts, and send password-reset emails.
- Search, filter, assign, reassign, or cancel orders (only online approved riders can be assigned), with full order details and failed delivery attempts visible only to admins.
- Resolve customer complaints (displayed with customer email) and explore sales, delivery, and customer analytics across multiple date ranges.

### Rider

- Apply to become a rider from the login screen and start delivering after admin approval.
- Control availability from the available orders screen or profile; offline riders clearly see that delivery requests are paused. Online/offline status is preserved across logout, and riders cannot switch offline while they have active assigned deliveries.
- View available deliveries while online and claim orders atomically. Customer contact and address details unlock only after claiming.
- Track assigned and completed deliveries with a compact daily, active-order, and average-time summary.
- Mark deliveries as delivered or return an order with a reason, and view personal delivery statistics in the profile.

## Tech Stack

| Layer | Technologies |
| :--- | :--- |
| **App** | Flutter, Dart, Provider |
| **Backend** | Firebase Authentication, Cloud Firestore, Cloud Functions (Node.js), Firebase Cloud Messaging |
| **Maps & Routing** | `flutter_map`, OpenStreetMap, OpenRouteService, OSRM / Nominatim fallback, `geolocator` |
| **Notifications** | Firebase Cloud Messaging, `flutter_local_notifications` |
| **Testing** | `flutter_test`, `firebase_auth_mocks`, `fake_cloud_firestore` |

## Pricing & Delivery

Delivery charges are calculated from the store location using road distance, total cart weight, and cart variety:

| Component | Tier | Fee |
| :--- | :--- | ---: |
| **Distance** | Up to 5 km / 5–10 km / over 10 km | Rs. 100 / Rs. 200 / Rs. 300 |
| **Weight** | Up to 5 kg / 5–10 kg / over 10 kg | Free / Rs. 50 / Rs. 100 |
| **Cart variety** | Up to 2 items / 3–5 items / over 5 items | Free / Rs. 25 / Rs. 50 |

**Order total = subtotal + delivery fee.** Deliveries beyond **20 km** are not accepted. Product weights are used for delivery calculation and stay hidden from the customer interface.

## Security & Data

- Role-based access is controlled through Firestore and a protected `roles/{uid}` collection. Admin accounts are provisioned manually, never through public signup.
- Customers can access only their own profiles, orders, complaints, and device tokens.
- Available-order summaries in `orderPool` contain no customer PII; contact and address details become available after a rider claims the order.
- Order claims and admin assignments require riders to be approved, active, and online; claims use a Firestore transaction so only the first eligible rider succeeds.
- Security rules enforce Cash on Delivery only, server timestamps, allowed status transitions, immutable delivery-attempt history on returns, delivery-fee calculations, and the 20 km delivery radius. No card details are collected or stored.

## Getting Started

### Prerequisites

- Flutter SDK with Dart 3.13+
- Android SDK and a connected Android device or emulator
- Internet access for Firebase, maps, and routing
- An OpenRouteService API key *(optional — keyless OSRM/Nominatim fallback is built in)*

### 1. Install dependencies

```powershell
flutter pub get
```

The project is already wired to Firebase, including `lib/firebase_options.dart` and `android/app/google-services.json`.

### 2. Configure Firebase

Enable **Authentication → Sign-in method → Email/Password** in the Firebase Console, then deploy the security rules:

```powershell
npx --yes firebase-tools deploy --only firestore:rules
```

For a fresh Firebase project, regenerate `lib/firebase_options.dart` and `android/app/google-services.json` before deploying the rules.

### 3. Create the first admin

1. Create an email/password user in **Firebase Console → Authentication → Users**.
2. Copy the user's UID.
3. Create `roles/{uid}` in Firestore with `role: "admin"` and `active: true`.
4. Sign in with that account to open the admin panel.

The product catalog starts empty. Sign in as admin, open **Products**, and add your first products.

### 4. Run the app

```powershell
flutter run --dart-define=ORS_API_KEY=<your-ors-key>
```

Without an API key, the app automatically falls back to OSRM routing and Nominatim search.

### 5. Push notifications (two mechanisms)

Devices register FCM tokens under `users/{uid}/devices/{token}` after notification permission is granted. Because FCM itself is free but Firebase Cloud Functions require the **Blaze** plan, `functions/` supports two server-side sending mechanisms:

- **Option A — Cloud Function (Blaze plan):** `functions/index.js` defines `notifyCustomerOnOrderAssigned`, a Firestore `onDocumentUpdated` trigger on `orders/{orderId}` that automatically sends pushes when an order becomes `assigned` or changes rider. Deploy with:
  ```powershell
  firebase deploy --only functions
  ```
- **Option B — Standalone watcher (free Spark plan):** `functions/watch-orders.js` uses `firebase-admin` to listen to the `orders` collection in real time without Cloud Functions:
  - Captures existing orders on startup so old orders never trigger duplicate notifications.
  - Detects transitions to `assigned` (or rider reassignments) and sends high-priority FCM multicast pushes on the `grocery_orders` channel with the `ic_stat_notifications` icon (batched up to 500 tokens per request).
  - Automatically deletes invalid or unregistered device tokens returned by FCM.
  - Reads Firebase Admin credentials from `FIREBASE_SERVICE_ACCOUNT_JSON` (raw JSON env var), `GOOGLE_APPLICATION_CREDENTIALS` (file path env var), or `functions/service-account.json` (gitignored and excluded from deploys).
  - Starts a built-in HTTP health endpoint (`/` and `/health`) when `PORT` is set, returning watcher readiness and tracked order count so it can run on free web-service hosts that require a bound port. Free-tier web services typically sleep when idle, so periodic pings to `/health` keep the listener awake.
  - Run locally with:
    ```powershell
    npm --prefix functions run watch-orders
    ```

In-app order tracking works with or without either push sender running.

## Project Structure

```text
lib/
├── models/       # Products, orders, users, roles, complaints, analytics
├── providers/    # Authentication, catalog, cart, and checkout state
├── services/     # Firebase, pricing, routing, and notification services
├── screens/      # Customer, rider, admin, and authentication flows
├── widgets/      # Shared UI components and order details
├── theme/        # Colors, typography, and category styling
└── utils/        # Validators, formatters, and cart helpers
functions/        # FCM Cloud Function (index.js) and standalone watcher (watch-orders.js)
test/             # Unit and widget tests
firestore.rules   # Firestore security rules
```

## Testing & Build

```powershell
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64
```

The generated APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

## Good to Know

- **Cash on Delivery only** — the Card option is intentionally unavailable and collects no payment details.
- **Client-side cart and totals** — security rules validate the delivery-fee formula and distance limit, but catalog item prices are trusted from the client.
- **In-memory cart** — cart contents and login cooldown reset when the app restarts.
- **API key handling** — pass `ORS_API_KEY` at build time with `--dart-define`; never commit it to source control.
- **Push notifications** — FCM delivery itself is free, but automatic order-accepted pushes require either the deployed Cloud Function (Blaze plan) or the standalone `functions/watch-orders.js` listener running with a service-account credential (never commit the key file).
- **Web hosting** — `firebase.json` configures Firebase Hosting to serve `build/web` with SPA rewrites; local native notifications are skipped on web.

<div align="center">
  <sub>Built with Flutter, Firebase, and OpenStreetMap.</sub>
</div>
