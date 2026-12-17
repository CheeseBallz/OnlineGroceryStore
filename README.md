# Online Grocery Store (Flutter)

A three-role Android grocery delivery app built with **Flutter + Provider**,
**Firebase Authentication (email/password)**, **Cloud Firestore**,
**OpenRouteService (ORS)** road routing and **OpenStreetMap** tiles.

It expands the CS-281 C++ console project into:

- **Customer** — sign up/login, browse a Firestore catalog, cart, delivery
  location picker with place search/current location, road-distance delivery
  fee, checkout (COD or simulated card), live My Orders, 11-digit profile
  phone, numbered-support complaints and push notifications when a rider
  accepts an order.
- **Admin** — predefined account only; manage products, rider applications,
  approved riders, all orders and numbered complaints (each opens its own
  full-screen detail/resolve page).
- **Rider** — self-signup from the login screen, admin approval, available
  orders with full details, atomic claim, deliver, or return an order with a
  required reason. Returned orders reappear in **Available** for every rider,
  including the rider who returned them.

## Current status

- `flutter analyze`: **No issues found**
- `flutter test`: **93 tests passed** (unit/service tests + widget checkout,
  swipe/nav, motion polish, complaint detail and login tests)
- Firebase project: `onlicerystore-7862c`
- `firestore.rules`: **deployed to `onlicerystore-7862c` on 2026-12-17** with
  `firebase deploy --only firestore:rules`; the rules include the
  `users/{uid}/devices/{token}` FCM token subcollection and compiled
  successfully.
- FCM order-accepted push: client registration, notification permission
  handling, foreground local notifications, Android setup and Cloud Function
  code (`functions/index.js`) are implemented and pass analyzer/tests. The
  Cloud Function **still needs deployment** with
  `firebase deploy --only functions`; that command is currently blocked
  because project `onlicerystore-7862c` is on the free Spark plan and Firebase
  requires the **Blaze (pay-as-you-go)** plan to enable Cloud Functions APIs.
  Upgrade at
  <https://console.firebase.google.com/project/onlicerystore-7862c/usage/details>
  and rerun the deploy.
- Release arm64 APK rebuilt after the latest UI batch at
  `build/app/outputs/flutter-apk/app-release.apk` (~21.9 MB). Install it on the
  phone for final customer-flow smoke testing.
- ORS API key is **not committed**. Pass it at build/run time with
  `--dart-define=ORS_API_KEY=<key>` and rotate it after the demo. Without a
  key, the app falls back to public OpenStreetMap routing/search (OSRM +
  Nominatim).
- Admin bootstrap is manual in the Firebase Console (see
  [Admin bootstrap](#4-admin-bootstrap-required-once)).

## Roles and workflows

### Customer (normal signup/login)

- Email/password signup writes `users/{uid}` and never creates a role document,
  so signup can never create an admin.
- Profile stores name, email, username and phone. Phone can be added/edited
  later in Profile, but it is **required before checkout** and is saved to the
  profile when continuing to the bill. Phone validation requires **exactly 11
  digits** (inputs accept digits only and cap at 11) across checkout, profile
  edit and rider signup/reapply. Profile no longer shows a delivery-address
  row; the delivery location is chosen in checkout's map picker and saved to
  the profile when continuing to the bill so Home's \"Deliver to\" stays in sync.
- Catalog is read live from Firestore `products` where `active == true`; the
  app only starts the catalog stream after authentication because product reads
  require a signed-in user.
- Search matches product name or category, case-insensitive and trimmed.
- Cart supports duplicate merge, quantities > 0 up to 100 with at most 2 decimal
  places, remove with confirmation, and subtotal/weight calculation.
- Checkout steps: **delivery details → bill summary → payment**.
  - Delivery location is chosen on an OpenStreetMap map picker with a pin,
    **Use current location** (device GPS via `geolocator`) and a place-search
    field (debounced Nominatim, or ORS/Pelias when `ORS_API_KEY` is present).
  - Confirming the pin with **Use this location** calls ORS reverse geocoding
    for an editable address and ORS driving directions from the fixed store
    location for the road distance.
  - If routing fails, checkout stays blocked and shows **Retry**; it never
    silently falls back to a guessed fee.
  - Billing address has a same-as-delivery checkbox; when unchecked, a separate
    billing address is required. If the delivery address is valid but the
    billing address is missing/invalid, tapping **Review bill** smoothly scrolls
    to the checkbox and blinks/highlights it twice while keeping the validation
    message visible.
  - Payment is Cash on Delivery (`cod`) or Card (simulated, `card`). No card
    number, PIN or CVV is stored or sent; no payment method is selected by
    default.
- Customer sees the **final delivery fee only** on the bill/order screens; the
  hidden weight and line-count inputs are not shown in customer UI.
- Orders are saved once as `status: "pending"` with a `TRK####` tracking ID and
  server timestamps. The cart is cleared only after the write succeeds.
- **My Orders** is a live Firestore stream with live order detail. Customer
  statuses are `pending`, `assigned`, `delivered`, `cancelled`. The assigned
  rider's **name is visible**; rider phone is never shown or stored on the
  order.
- Complaints (1–100 chars) are written to `complaints`; the Support tab no
  longer has the "Rate your experience" section (FAQ remains).
- The customer shell has a floating glassmorphic bottom navigation pill with a
  gradient knob that animates between destinations with a horizontal
  stretch/vertical squash motion. The five main tabs live in a `PageView`:
  swiping left/right changes pages and keeps the nav selection/knob in sync,
  while tapping a tab animates the same page view. Shop remains a separate
  overlay with no swipe. Overscrolling before Home or past Profile rubberbands
  with the drag and springs back without changing tabs. Home plays a top-down
  feathered mask reveal and Profile stages outer containers before inner content
  with a small overshoot on every visit; the order-success badge pulses once
  with a single fading ring after pop-in. All motion respects reduced-motion
  settings and data refreshes do not replay it. Scrollable customer tabs reserve
  bottom clearance using the real safe-area inset, so content, the Cart
  totals/Proceed panel and the Shop floating cart bar are never covered; the
  knob is hidden on the Shop page.
- On entering the customer shell, Android 13+/iOS notification permission is
  requested once if not determined. Profile shows notification status with
  **Turn on** / **Settings** actions. Device FCM tokens are stored at
  `users/{uid}/devices/{token}` and removed on logout. Foreground messages show
  a local notification on the `grocery_orders` channel through
  `flutter_local_notifications`.

### Admin (predefined only)

- Admin is never available through signup. Create the Auth user manually in the
  Firebase Console and add `roles/{uid}` with `role: "admin"`, `active: true`.
- Panel features:
  - **Products**: add/edit `name`, `price`, `unit`, `category`, hidden
    `weightKg` and active state; toggle active to soft-delete/hide; seed the 20
    starter products when the catalog is empty. No stock counts.
  - **Rider applications**: view pending applications (name, email, phone,
    CNIC, license, vehicle), approve or reject.
  - **Approved riders**: view rider details, enable/disable a rider, send a
    password-reset email. Disabling updates both `roles/{uid}` and
    `riderRequests/{uid}` and the rider is moved to the disabled screen live.
  - **Orders**: view all orders with full details, assign/reassign an approved
    active rider, unassign, or cancel. Delivered/cancelled orders are closed.
  - **Complaints**: filter unresolved only; each complaint is numbered
    (`#1`, `#2`, …) in the displayed list and opens an independent full-screen
    detail page with complaint/customer/time details and **Mark resolved**.

### Rider (self-signup from login screen)

- Signup fields: name, email, phone, password, CNIC, license number, vehicle
  number. No rider photo.
- Application is written to `riderRequests/{uid}` with `status: "pending"` and
  no role document; the rider sees a pending screen until approved.
- Rejected riders can edit their details and reapply, which moves the request
  back to `pending` for admin review. Approved riders cannot edit CNIC, license
  or vehicle details from the app, and rules deny those updates.
- Rider panel:
  - **Available**: pending orders with full customer/order details. Returned
    orders immediately reappear here for **every** rider, including the rider
    who returned them.
  - **Accept order**: Firestore transaction atomically checks the order is
    still pending, then sets `assigned`, `riderId`, `riderName` and
    `assignedAt`. Only the first rider succeeds.
  - **My deliveries**: orders assigned to this rider, including delivered
    history.
  - **Mark delivered**: assigned rider only; sets `delivered` and
    `deliveredAt`.
  - **Unable to deliver**: requires a reason; returns the order to `pending`,
    clears rider fields and logs a `deliveryAttempts` entry. The legacy
    `blockedRiderIds` field is still readable on older orders but is ignored by
    the app and rules, so any rider (including the returner) can accept again.
- Roles and access are watched live through Firestore snapshots, so approval,
  rejection, disabling and reapply are reflected without logging out.

## Pricing and delivery fee

The store location is fixed at **33.713806, 73.024694**
(33°42'49.7"N, 73°01'28.9"E).

```text
distanceFee    = 100  if road km <= 5
                 200  if road km <= 10
                 300  if road km > 10

weightSurcharge = 0   if total kg <= 5
                  50  if total kg <= 10
                  100 if total kg > 10

itemSurcharge   = 0   if distinct cart lines <= 2
                  25  if distinct cart lines <= 5
                  50  if distinct cart lines > 5

deliveryFee = distanceFee + weightSurcharge + itemSurcharge
total       = round2(subtotal + deliveryFee)
```

- `weightKg` is a per-unit hidden shipping weight stored on each product and
  editable by admin. Total weight = Σ(product.weightKg × quantity).
- Distinct lines = number of cart lines after duplicate merge.
- Customer UI shows only the final `deliveryFee`; it does not show the weight or
  line surcharge breakdown or per-product hidden weights. (The weight is hidden
  from the UI, not a cryptographic secret in the product document.)
- `PricingService` is the single pure-Dart source of truth for cart subtotal,
  weight, line count, fee and total; it has no Flutter/Firebase imports.
- Loyalty points and discounts remain removed. The old flat Rs. 500 fee is
  superseded by the formula above.

See [docs/REQUIREMENTS_CHANGELOG.md](docs/REQUIREMENTS_CHANGELOG.md) for the
full change history.

## Firestore data model

### `users/{uid}`

| Field | Type | Notes |
|---|---|---|
| `name` | string | trimmed at sign-up |
| `email` | string | trimmed at sign-up |
| `username` | string | profile field; login uses email |
| `phone` | string | initially empty; editable in Profile/checkout; required before checkout |
| `createdAt` | timestamp | server timestamp |
| `updatedAt` | timestamp | set when phone is saved |

### `users/{uid}/devices/{token}`

One document per registered FCM device token; the token itself is the document
ID (stored by `NotificationService` while signed in and deleted on logout).

| Field | Type | Notes |
|---|---|---|
| `token` | string | FCM registration token (same as document ID) |
| `platform` | string | `android` / `ios` / `web` / etc. |
| `updatedAt` | timestamp | server timestamp |

The owning user UID is the parent `users/{uid}` path; writes use
`SetOptions(merge: true)` and the Cloud Function reads document IDs as tokens.
Only the owning user can read/write these device documents (rules). The
`notifyCustomerOnOrderAssigned` Cloud Function reads them with the Admin SDK
and deletes tokens that FCM reports as invalid/unregistered.

### `roles/{uid}`

Only admins write this collection. Readable by the owner and admins.

| Field | Type | Notes |
|---|---|---|
| `role` | string | `"admin"` or `"rider"` |
| `active` | bool | `false` disables the account |
| `updatedAt` | timestamp | server timestamp |

### `riderRequests/{uid}`

| Field | Type | Notes |
|---|---|---|
| `name`, `email`, `phone`, `cnic`, `licenseNumber`, `vehicleNumber` | string | application details |
| `status` | string | `pending`, `approved`, `rejected` |
| `active` | bool | disabled riders keep `approved` but become `active: false` |
| `reviewedBy` | string/null | admin UID |
| `reviewedAt` | timestamp/null | server timestamp on review |
| `createdAt`, `updatedAt` | timestamp | server timestamps |

### `products/{id}`

| Field | Type | Notes |
|---|---|---|
| `name` | string | display name |
| `price` | number | rupees per unit |
| `unit` | string | kg, dozen, liter, packet, etc. |
| `category` | string | default `Other` |
| `weightKg` | number | hidden per-unit shipping weight in kg |
| `active` | bool | soft delete/hide; customer queries read `active == true` only |
| `createdAt`, `updatedAt` | timestamp | server timestamps |

No stock count field.

### `orders/{id}`

| Field | Type | Notes |
|---|---|---|
| `uid` | string | customer Auth UID |
| `items` | array of maps | `{name, qty, unit, unitPrice, lineTotal, productId, weightKg}` |
| `subtotal` | number | from `PricingService` |
| `deliveryFee` | number | distance + weight + item surcharge |
| `total` | number | `round2(subtotal + deliveryFee)` |
| `paymentMethod` | string | only `cod` or `card` |
| `deliveryAddress`, `billingAddress` | string | resolved billing address |
| `distanceKm` | number | ORS road distance from store |
| `trackingId` | string | `TRK` + 4 random digits |
| `customerName`, `customerPhone` | string | checkout contact |
| `deliveryLat`, `deliveryLng` | number | selected map pin |
| `totalWeightKg`, `lineCount` | number/int | hidden fee inputs snapshot |
| `status` | string | `pending`, `assigned`, `delivered`, `cancelled` |
| `riderId`, `riderName` | string/null | assigned rider; rider name shown to customer, no rider phone field |
| `deliveryAttempts` | array of maps | `{riderId, riderName, reason, at}` |
| `blockedRiderIds` | array of strings | legacy field from earlier builds; still parsed/stored but **ignored** (returned orders are available to all riders) |
| `assignedAt`, `deliveredAt`, `cancelledAt`, `createdAt`, `updatedAt` | timestamp/null | server timestamps where set by services |

There is no discount, loyalty, card number/PIN/CVV or rider phone field.

### `complaints/{id}`

| Field | Type | Notes |
|---|---|---|
| `uid` | string | customer Auth UID |
| `text` | string | 1–100 characters |
| `resolved` | bool | created `false`; admin can set `true` |
| `resolvedAt` | timestamp/null | server timestamp |
| `createdAt` | timestamp | server timestamp |

### Security rules summary

`firestore.rules` (version 2) enforces:

- `users/{uid}`: owner or admin read; owner create/update; admin update; delete
  denied. Nested `users/{uid}/devices/{deviceId}` tokens are owner-only
  read/create/update/delete.
- `roles/{uid}`: owner or admin read; **only admin writes** (the first admin is
  created manually in the Console).
- `riderRequests/{uid}`: owner/admin read; owner create as `pending` with the
  required string fields; owner can update only `rejected → pending`; admin can
  approve/reject/disable/delete.
- `products/{id}`: signed-in read of active products (admin can read all);
  admin-only create/update/delete.
- `orders/{id}`: signed-in customer create for own UID as `pending` with
  `riderId == null`; read by owner, admin, or rider when order is pending or
  assigned to that rider; update by admin, or by a rider performing only the
  claim (`pending → assigned`), return (`assigned → pending` with attempts, and
  legacy `blockedRiderIds` field allowed but ignored), or deliver
  (`assigned → delivered`) transitions. Delete denied.
- `complaints/{id}`: signed-in owner create with text 1–100 chars and
  `resolved == false`; admin read/update; delete denied.
- Everything else denied.

Totals and prices are computed on the client for this course project, so rules
verify ownership, roles, statuses and allowed fields but **do not verify the
delivery-fee arithmetic**. The only Cloud Function is
`notifyCustomerOnOrderAssigned` (`functions/index.js`, Node 22), which sends FCM
pushes when an order becomes `assigned`; deploying it requires the **Blaze
plan** (see section 6 of [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md)).
Firestore rules still work on the Spark plan.

## Architecture

```text
lib/
  main.dart                     Firebase init + MultiProvider + MaterialApp
  app_routes.dart               named routes / onGenerateRoute
  firebase_options.dart         generated FlutterFire options
  config/
    app_config.dart             store coordinates + ORS_API_KEY dart-define
  data/
    catalog.dart                20 starter products (seed only)
  models/
    product.dart                Firestore product + hidden weightKg
    cart_item.dart              line + line weight
    user_profile.dart
    order.dart                  Order, OrderItem, DeliveryAttempt, statuses
    complaint.dart
    role_models.dart            UserRole, RiderApplicationStatus, UserAccess
  services/
    auth_service.dart           AuthService interface, AuthUser, AuthFailure
    firebase_auth_service.dart  Auth + users profile + rider signup rollback
    catalog_service.dart        Firestore products CRUD/seed/streams
    role_service.dart           roles, rider applications, approval/disable
    order_service.dart          place/claim/return/deliver/admin transitions
    complaint_service.dart      submit/list/resolve complaints
    pricing_service.dart        pure-Dart distance/weight/item pricing
    route_service.dart          ORS/Nominatim routing, reverse geocode, searchPlaces
    location_service.dart       geolocator wrapper for current location
    notification_service.dart   FCM tokens, permission states, foreground local alerts
  theme/
    layout_metrics.dart         floating customer nav clearance constants
  providers/
    auth_provider.dart          session, access stream, throttling, rider signup
    catalog_provider.dart       auth-aware live active-product stream
    cart_provider.dart          in-memory cart, totals, logout reset
    checkout_provider.dart      checkout state, order build, 15 s write
  screens/
    auth_gate.dart              role-based routing
    login.dart, signup.dart, recover_password.dart, change_password.dart
    profile.dart, account_menu.dart, store_menu.dart
    search_add.dart, menu_add.dart, cart.dart
    checkout.dart               3-step flow with map pin + phone + billing
    map_picker.dart             OSM map pin + ORS confirmation/retry
    order_success.dart, my_orders.dart, support.dart
    rider_signup.dart, rider_status.dart
    admin/
      admin_home.dart, admin_products.dart, admin_riders.dart,
      admin_orders.dart, admin_complaints.dart, admin_complaint_detail.dart
    customer/
      customer_shell.dart      floating glass nav + notification sync
      home_tab.dart, shop_tab.dart, cart_tab.dart, orders_tab.dart,
      support_tab.dart, profile_tab.dart
    rider/
      rider_home.dart, rider_order_detail.dart
  utils/
    validators.dart, formatters.dart
  widgets/
    ...                         shared themed UI components
functions/
  index.js                      notifyCustomerOnOrderAssigned FCM trigger
  package.json
test/
  pricing_service_test.dart
  validators_test.dart
  catalog_test.dart
  cart_provider_test.dart
  auth_provider_test.dart
  checkout_provider_test.dart
  checkout_flow_test.dart
  order_service_test.dart
  role_service_test.dart
  route_service_test.dart
```

### Provider graph

```text
AuthService ────────> AuthProvider ──────> AuthGate (role routing)
RoleService ────────> AuthProvider (live roles/{uid} + riderRequests/{uid})
                              │
                              ├── ChangeNotifierProxyProvider ──> CatalogProvider
                              │        (CatalogService)           active products
                              │
                              ├── ChangeNotifierProxyProvider ──> CartProvider
                              │        (PricingService)           reset on logout
                              │
                              └── ChangeNotifierProxyProvider ──> CheckoutProvider
                                       (OrderService + PricingService)
                                                                   reset on logout

CatalogService ───────> CatalogProvider, AdminProductsScreen
OrderService ─────────> CheckoutProvider, MyOrders, AdminOrders, Rider screens
ComplaintService ─────> SupportScreen, AdminComplaintsScreen
RoleService ──────────> AuthProvider, AdminRiders, AdminOrders, RiderReapply
RouteService ─────────> MapPickerScreen
PricingService ───────> CartProvider, CheckoutProvider, bill screens
```

- `AuthProvider` subscribes to `authStateChanges` once in its constructor; when
  a user signs in it subscribes to `RoleService.watchAccess(uid)` and keeps the
  splash visible until the role is known, so an admin or rider never briefly
  sees the customer shell.
- `CatalogProvider` starts its Firestore stream only after a user exists,
  because product reads require authentication.
- `CartProvider`, `CheckoutProvider` and `CatalogProvider` are
  `ChangeNotifierProxyProvider`s that reset on logout/account switch.
- Notifiers receive services through constructors and never import Firebase
  directly. Firebase imports live in `main.dart`, service implementations and
  model `fromMap` helpers.

### Why the abstractions

`AuthService`, `RoleService`, `CatalogService`, `OrderService`,
`ComplaintService` and `RouteService` are interfaces so tests inject fakes and
screens/providers depend on boundaries. The real implementations
(`FirebaseAuthService`, `FirestoreRoleService`, `FirestoreCatalogService`,
`FirestoreOrderService`, `FirestoreComplaintService`, `OrsRouteService`) keep
Firebase/HTTP error mapping and retry messages in one place.

## Validation rules

| Input | Rule |
|---|---|
| Email | simple `name@domain.tld` pattern |
| Password | ≥ 6 chars, ≥ 1 digit, ≥ 1 of `! @ # $ % &` |
| Phone | **exactly 11 digits** after removing non-digits; digits-only input capped at 11; required before checkout and on rider signup/reapply |
| CNIC | exactly 13 digits |
| License number | trimmed, at least 4 characters |
| Vehicle number | trimmed, at least 3 characters |
| Card number / PIN / CVV | exactly 16 / 4 / 3 digits (simulated, never stored) |
| Quantity | > 0, ≤ 100, at most 2 decimals |
| Product price / weight | finite number > 0 |
| Address | trimmed, at least 5 characters |
| Complaint | trimmed, 1–100 characters |
| Return reason | trimmed, at least 3 characters |

## Setup and run

### 1. Prerequisites

- Flutter SDK (checked with Flutter 3.47.7 / Dart 3.13.5)
- Android SDK + a physical Android phone or emulator
- Internet access for Firebase, ORS and OpenStreetMap tiles
- An OpenRouteService API key for map routing (free tier is enough for the
  demo)

### 2. Install packages

```powershell
flutter pub get
```

Firebase is already connected in this workspace:

- `lib/firebase_options.dart` (project `onlicerystore-7862c`)
- `android/app/google-services.json`
- Google Services Gradle plugin applied
- `.firebaserc` points at `onlicerystore-7862c`

If you reconfigure Firebase on another machine, follow
[docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md).

### 3. Firestore rules and Email/Password

- **Authentication → Sign-in method → Email/Password** must be enabled.
- `firestore.rules` is already deployed to `onlicerystore-7862c` (compiled
  successfully on 2026-12-17). After editing rules, publish them from
  **Firestore Database → Rules** or run:

```powershell
npx firebase-tools deploy --only firestore:rules --project onlicerystore-7862c
```

No composite indexes are required: list queries avoid composite sorts and sort
client-side after streaming.

### 4. Admin bootstrap (required once)

Admin is intentionally not available through signup.

1. Firebase Console → **Authentication → Users → Add user**: create the admin
   email/password account.
2. Copy the new user's **UID**.
3. Firestore Database → **Start collection** `roles` → document ID = that UID
   with fields:
   - `role` (string): `admin`
   - `active` (boolean): `true`
4. Sign in to the app with that account; `AuthGate` routes to the admin panel.
   The app watches `roles/{uid}` live, so adding the document while signed in
   also switches to admin without a restart.

### 5. Seed the catalog (first run)

1. Sign in as admin → **Products**.
2. If the catalog is empty, tap **Seed starter catalog** to write the 20
   products from `lib/data/catalog.dart` to Firestore `products`.
3. Edit prices, units, categories, hidden `weightKg` or hide products with the
   active switch. Product reads require authentication, so the customer
   catalog loads only after sign-in.

### 6. Run (optional ORS key)

```powershell
flutter devices
flutter run -d <device-id> --dart-define=ORS_API_KEY=<your-ors-key>
```

- Do **not** commit the ORS key or put it in source. Rotate it after the demo.
- Android Studio: add `--dart-define=ORS_API_KEY=<your-ors-key>` to the run
  configuration's **Additional run args**.
- When `ORS_API_KEY` is provided, ORS/Pelias handles routing, reverse
  geocoding and place search. Without it, the app automatically uses the
  keyless OpenStreetMap fallback (OSRM demo for road distance, Nominatim for
  address labels and place search).
- The map picker also offers **Use current location** using device GPS
  (`geolocator`); location permission is requested at that moment. Confirming
  with **Use this location** computes address/distance and returns the chosen
  pin to checkout.
- If routing is unreachable, the map picker shows an error with Retry and
  checkout stays blocked; it does not guess a fee.
- The fixed store coordinates are in `lib/config/app_config.dart`.

### 7. Push notifications (FCM + Cloud Function)

Order-accepted notifications use Firebase Cloud Messaging with a Firestore
trigger Cloud Function in `functions/index.js`
(`notifyCustomerOnOrderAssigned`):

- When `orders/{orderId}` becomes `status: "assigned"` (with a rider), the
  function reads device tokens from `users/{customerUid}/devices/*` and sends
  a multicast notification with title/body naming the rider and tracking ID.
- Invalid/unregistered tokens returned by FCM are pruned automatically.
- On the client, `NotificationService` requests Android 13+/iOS notification
  permission once when entering the customer shell, stores the FCM token under
  `users/{uid}/devices/{token}`, listens for token refresh, shows foreground
  messages through local notification channel `grocery_orders`, and removes the
  device token before logout. Profile shows notification status and
  **Turn on** / **Settings** actions.
- `firestore.rules` for the device-token subcollection are already deployed.

**Cloud Function deployment requires the Blaze (pay-as-you-go) plan.** The
first deploy attempt on 2026-12-17 was blocked by Firebase because
`cloudfunctions.googleapis.com` / `cloudbuild.googleapis.com` require Blaze.
After upgrading the project from Spark to Blaze at
<https://console.firebase.google.com/project/onlicerystore-7862c/usage/details>:

```powershell
cd functions
npm install
cd ..
firebase deploy --only functions --project onlicerystore-7862c
```

Cloud Functions uses Node 22 (`firebase-functions ^7.4.1`,
`firebase-admin ^14.7.0`) with dependency install performed by the Firebase
CLI. Verify the function exists in Firebase Console → Functions, then sign in
as a customer device, accept the notification prompt, and trigger an order
assignment (rider Accept or admin Assign) to confirm the push arrives. Until
the function is deployed, no push is sent; the in-app rider/order UI still
works.

## Tests

```powershell
flutter analyze
flutter test
```

The suite uses fakes and never touches real Firebase. Current result: **93
tests passed**.

| Test file | Covers |
|---|---|
| `pricing_service_test.dart` | distance tiers, weight tiers, item tiers, combined fee, total, rounding, empty cart |
| `validators_test.dart` | password, email, exactly-11-digit phone, CNIC, license/vehicle, card/PIN/CVV, quantity, address, complaint |
| `catalog_test.dart` | 20 starter products, unique names, valid prices/weights/categories |
| `cart_provider_test.dart` | add, duplicate merge, 100 cap, weight/subtotal, remove, clear, logout/account reset |
| `auth_provider_test.dart` | failed attempts, 3-attempt cooldown, expiry, success reset, generic recovery, logout device cleanup ordering/error resilience |
| `login_screen_test.dart` | login validation and keep-me-signed-in UI |
| `checkout_provider_test.dart` | calculated fee/order build, TRK ID, same-as-delivery, phone/map-pin/payment requirements, failure state |
| `checkout_flow_test.dart` | widget flow: delivery details → bill → payment → success, order saved, cart cleared |
| `order_service_test.dart` | pending order shape/server timestamps, no card fields, atomic first claim, second claim rejected, return attempt logged and returned order available to the returner, delivered/closed rules, admin assign/unassign/cancel |
| `role_service_test.dart` | pending access, approval writes role/request, reject + reapply, disable both docs, approved rider stream, live `watchAccess` transition |
| `route_service_test.dart` | current `api.heigit.org` Pelias reverse + ORS directions URLs, response parsing, missing-key block, keyless OSRM/Nominatim fallback, Pelias/Nominatim place search and friendly failures |
| `admin_complaints_test.dart` | displayed complaint numbering (`#1`, `#2`, …), resolving on independent detail page, resolved-filter renumbering |
| `customer_shell_test.dart` | horizontal swipe/nav sync, first/last-tab rubberband bounce and spring-back, Home mask replay/data-refresh hold, staged Profile replay/no-refresh hold, reduced-motion shortcuts |
| `order_success_motion_test.dart` | one-shot check-badge pulse and soft ring after pop-in, reduced-motion skip |

## Known limitations and assumptions

- **Client-side totals.** Firestore rules enforce ownership, roles, statuses and
  allowed transitions but cannot recompute the delivery fee. This is acceptable
  for the course scope; production would use a trusted backend (Cloud Functions
  or a server), which is explicitly out of scope here.
- **Hidden weight is UI-level.** Customers do not see `weightKg` or the
  surcharge breakdown in the app, but authenticated clients can read product
  documents that contain `weightKg`. True secrecy would need server-side
  separation.
- **ORS key in client build.** `--dart-define` embeds the key in the app binary;
  rotate it after the demo and restrict it in the ORS dashboard.
- **Map tile usage.** OpenStreetMap's public tile server is used directly for
  the demo; production should use a tile provider with an appropriate usage
  policy.
- **Simulated card payment.** No payment gateway. Card fields are validated,
  obscured and discarded; only `cod`/`card` is stored.
- **In-memory cart.** The cart is not persisted across app restarts.
- **Client-side cooldown.** The 3-attempt/30-second login cooldown lives in
  `AuthProvider`; restarting the app clears local state. Firebase also applies
  its own throttling.
- **Timeout ambiguity.** If a Firestore write completes after the 15-second
  timeout, the client may show failure while the order exists; retrying could
  create a duplicate. Production would use an idempotency key.
- **Old v1 orders are not migrated.** Earlier orders may have
  `status: "locked"`; they remain readable by their owner/admin but do not enter
  the rider pending pool. New orders use `pending/assigned/delivered/cancelled`.
- **Manual admin bootstrap.** There is no admin signup or admin-management UI;
  the first admin role is created in the Console as above.
- **Cloud Function not yet deployed.** The FCM order-accepted push function
  and client token/permission handling are implemented, but project
  `onlicerystore-7862c` is currently on the Spark plan. Firebase requires Blaze
  billing to deploy Cloud Functions; until upgraded/deployed, no background
  push is delivered. Foreground/in-app status still updates via Firestore.
- **Physical Android device smoke test pending.** The release arm64 APK built
  successfully (`build/app/outputs/flutter-apk/app-release.apk`), but no phone
  was attached to ADB during the final verification session. Install and run
  the demo checklist below on a physical device before submission.
- **Notification delivery depends on OS permission and network.** If the user
  permanently denies notifications on iOS or Android, Profile shows
  **Settings** to open app settings; tokens are removed while permission is
  denied and re-registered when granted.
- **No product or rider photos** by scope.

## Demo checklist

1. Firebase Console: Email/Password enabled; `roles/{adminUid}` exists with
   `role: "admin"`, `active: true`; rules are the deployed version; Blaze plan
   enabled and `notifyCustomerOnOrderAssigned` deployed (for push).
2. `flutter pub get`, `flutter analyze`, `flutter test` — clean, 87 passing.
3. Admin sign-in → Products → Seed starter catalog → verify 20 products in
   Firestore; edit a product's hidden weight; hide one and confirm it disappears
   from customer browsing.
4. Customer signup/login → floating glass nav pill visible with sliding
   squash/stretch knob; swipe left/right and confirm the pages and nav knob stay
   in sync; notification permission prompt appears once (Android 13+/iOS);
   My Orders empty; browse catalog; add items; merge a duplicate; remove one.
   Check Profile notification status On/Turn on/Settings and confirm the old
   delivery-address row is gone.
5. Customer signup phone: verify fewer/more than 11 digits is rejected and
   inputs accept digits only (same rule in Profile edit and rider signup/reapply).
6. Checkout without phone / without map pin → blocked with clear messages. Add
   phone in Profile or at checkout; open map picker; test place search by text
   (keyless Nominatim, or ORS/Pelias with key), **Use current location** (GPS
   permission prompt), and pin tap; tap **Use this location** → ORS address and
   distance; verify route failure shows Retry when offline.
7. Check bill shows only final delivery fee; test same-as-delivery checked and
   unchecked; with it unchecked and billing blank, tap **Review bill** and
   confirm the page scrolls to the checkbox and double-blinks it. Choose COD or
   Card; place order. Confirm:
   - success screen shows `TRK####` and Pending;
   - cart cleared; Back cannot return to checkout;
   - `orders/{id}` has calculated fee, pending status, no card fields;
   - My Orders lists it live.
8. Rider signup from login screen with 11-digit phone → pending screen; admin
   sees application → approve; rider app switches to rider panel live.
9. Rider accepts available order → order becomes assigned; customer My Orders
   shows Assigned and rider name (no phone). If Cloud Function is deployed, the
   customer device receives the “Rider accepted your order” push (foreground
   shows local notification; background/tray also works). Try a second rider:
   claim rejected.
10. Rider **Unable to deliver** with reason → order returns to pending, attempt
    logged in `deliveryAttempts`; the same rider sees it in **Available** again
    and can accept it (as can any other rider). Mark delivered → customer sees
    Delivered; admin sees closed order.
11. Admin orders: assign/reassign/unassign a pending/assigned order; cancel an
    order and confirm customer status Cancelled. Disable a rider and confirm the
    rider app shows Account disabled; send password reset email.
12. Reject a rider application; rider sees rejected screen; edit/reapply; admin
    sees pending again.
13. Submit a complaint as customer (Support has no rating section; FAQ remains);
    admin sees complaints numbered `#1`, `#2`, … in the displayed filter; tap
    one to open its independent detail page and mark resolved; confirm filter
    changes numbering.
14. Logout and log in as another account; confirm cart/checkout state is empty
    AND the previous token was removed from `users/{uid}/devices` (device
    documents require owner rules).

## Documentation

- [Firebase setup and troubleshooting](docs/FIREBASE_SETUP.md)
- [Requirements changelog](docs/REQUIREMENTS_CHANGELOG.md)
- [Viva cheat sheet](docs/VIVA_CHEATSHEET.md)
