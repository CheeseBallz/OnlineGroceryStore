# Online Grocery Store (Flutter)

A three-role Android grocery delivery app built with **Flutter + Provider**,
**Firebase Authentication (email/password)**, **Cloud Firestore**,
**OpenRouteService (ORS)** road routing and **OpenStreetMap** tiles.

It expands the CS-281 C++ console project into:

- **Customer** — sign up/login, browse a Firestore catalog, cart, map-pin
  delivery location, road-distance delivery fee, checkout (COD or simulated
  card), live My Orders, profile phone, complaints.
- **Admin** — predefined account only; manage products, rider applications,
  approved riders, all orders and complaints.
- **Rider** — self-signup from the login screen, admin approval, available
  orders with full details, atomic claim, deliver, or return an order with a
  required reason.

## Current status

- `flutter analyze`: **No issues found**
- `flutter test`: **66 tests passed** (unit/service tests + one widget checkout
  flow)
- Firebase project: `onlicerystore-7862c`
- `firestore.rules`: **deployed to `onlicerystore-7862c` on 2026-12-17** using
  `npx firebase-tools deploy --only firestore:rules`; the rules compiled
  successfully.
- Android device run is still pending in this workspace because the Android
  SDK/Java toolchain is not installed here. Run the demo checklist on a physical
  Android phone before submission.
- ORS API key is **not committed**. Pass it at build/run time with
  `--dart-define=ORS_API_KEY=<key>` and rotate it after the demo.
- Admin bootstrap is manual in the Firebase Console (see
  [Admin bootstrap](#4-admin-bootstrap-required-once)).

## Roles and workflows

### Customer (normal signup/login)

- Email/password signup writes `users/{uid}` and never creates a role document,
  so signup can never create an admin.
- Profile stores name, email, username and phone. Phone can be added/edited
  later in Profile, but it is **required before checkout** and is saved to the
  profile when continuing to the bill.
- Catalog is read live from Firestore `products` where `active == true`; the
  app only starts the catalog stream after authentication because product reads
  require a signed-in user.
- Search matches product name or category, case-insensitive and trimmed.
- Cart supports duplicate merge, quantities > 0 up to 100 with at most 2 decimal
  places, remove with confirmation, and subtotal/weight calculation.
- Checkout steps: **delivery details → bill summary → payment**.
  - Delivery location is chosen by tapping an OpenStreetMap pin.
  - Confirming the pin calls ORS reverse geocoding for an editable address and
    ORS driving directions from the fixed store location for the road distance.
  - If routing fails, checkout stays blocked and shows **Retry**; it never
    silently falls back to a guessed fee.
  - Billing address has a same-as-delivery checkbox; when unchecked, a separate
    billing address is required.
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
- Complaints (1–100 chars) are written to `complaints`; FAQ and local-only
  star rating remain in Support.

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
  - **Complaints**: filter unresolved only and mark complaints resolved.

### Rider (self-signup from login screen)

- Signup fields: name, email, phone, password, CNIC, license number, vehicle
  number. No rider photo.
- Application is written to `riderRequests/{uid}` with `status: "pending"` and
  no role document; the rider sees a pending screen until approved.
- Rejected riders can edit their details and reapply, which moves the request
  back to `pending` for admin review. Approved riders cannot edit CNIC, license
  or vehicle details from the app, and rules deny those updates.
- Rider panel:
  - **Available**: pending orders that are not blocked for this rider, with full
    customer/order details.
  - **Accept order**: Firestore transaction atomically checks the order is
    still pending, the rider is not blocked, then sets `assigned`, `riderId`,
    `riderName` and `assignedAt`. Only the first rider succeeds.
  - **My deliveries**: orders assigned to this rider, including delivered
    history.
  - **Mark delivered**: assigned rider only; sets `delivered` and
    `deliveredAt`.
  - **Unable to deliver**: requires a reason; returns the order to `pending`,
    logs a `deliveryAttempts` entry and adds the rider to `blockedRiderIds`, so
    that rider can never reaccept the same order.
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
| `blockedRiderIds` | array of strings | riders who returned the order and may not reaccept it |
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
  denied.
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
  claim (`pending → assigned`), return (`assigned → pending` with attempts/block
  fields), or deliver (`assigned → delivered`) transitions. Delete denied.
- `complaints/{id}`: signed-in owner create with text 1–100 chars and
  `resolved == false`; admin read/update; delete denied.
- Everything else denied.

Totals and prices are computed on the client for this course project, so rules
verify ownership, roles, statuses and allowed fields but **do not verify the
delivery-fee arithmetic**. There are no Cloud Functions and no paid Firebase
plan dependency.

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
    route_service.dart          ORS reverse geocode + directions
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
      admin_orders.dart, admin_complaints.dart
    rider/
      rider_home.dart, rider_order_detail.dart
  utils/
    validators.dart, formatters.dart
  widgets/
    add_to_cart_dialog.dart, cart_badge_button.dart, product_tile.dart,
    order_details.dart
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
| Phone | 10–15 digits after removing non-digits; required before checkout |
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

### 6. Run with the ORS key

```powershell
flutter devices
flutter run -d <device-id> --dart-define=ORS_API_KEY=<your-ors-key>
```

- Do **not** commit the ORS key or put it in source. Rotate it after the demo.
- Android Studio: add `--dart-define=ORS_API_KEY=<your-ors-key>` to the run
  configuration's **Additional run args**.
- Without the key, the map picker still opens, but confirming a pin shows the
  configuration error and checkout remains blocked; it does not guess a fee.
- The fixed store coordinates are in `lib/config/app_config.dart`.

## Tests

```powershell
flutter analyze
flutter test
```

The suite uses fakes and never touches real Firebase. Current result: **66
tests passed**.

| Test file | Covers |
|---|---|
| `pricing_service_test.dart` | distance tiers, weight tiers, item tiers, combined fee, total, rounding, empty cart |
| `validators_test.dart` | password, email, phone, CNIC, license/vehicle, card/PIN/CVV, quantity, address, complaint |
| `catalog_test.dart` | 20 starter products, unique names, valid prices/weights/categories |
| `cart_provider_test.dart` | add, duplicate merge, 100 cap, weight/subtotal, remove, clear, logout/account reset |
| `auth_provider_test.dart` | failed attempts, 3-attempt cooldown, expiry, success reset, generic recovery |
| `checkout_provider_test.dart` | calculated fee/order build, TRK ID, same-as-delivery, phone/map-pin/payment requirements, failure state |
| `checkout_flow_test.dart` | widget flow: delivery details → bill → payment → success, order saved, cart cleared |
| `order_service_test.dart` | pending order shape/server timestamps, no card fields, atomic first claim, second claim rejected, return reason/attempt/block, delivered/closed rules, admin assign/unassign/cancel |
| `role_service_test.dart` | pending access, approval writes role/request, reject + reapply, disable both docs, approved rider stream, live `watchAccess` transition |
| `route_service_test.dart` | current `api.heigit.org` Pelias reverse + ORS directions URLs, response parsing, missing-key block, friendly failure |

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
- **Physical Android run pending.** This workspace has `flutter analyze` and
  tests clean, but no Android SDK/Java toolchain for an APK/device run. Complete
  the checklist on a physical phone.
- **No product or rider photos** by scope.

## Demo checklist

1. Firebase Console: Email/Password enabled; `roles/{adminUid}` exists with
   `role: "admin"`, `active: true`; rules are the deployed version.
2. `flutter pub get`, `flutter analyze`, `flutter test` — clean, 66 passing.
3. Admin sign-in → Products → Seed starter catalog → verify 20 products in
   Firestore; edit a product's hidden weight; hide one and confirm it disappears
   from customer browsing.
4. Customer signup/login → My Orders empty; browse catalog; add items; merge a
   duplicate; remove one.
5. Checkout without phone / without map pin → blocked with clear messages. Add
   phone in Profile or at checkout; choose map pin → confirm ORS address and
   distance; verify route failure shows Retry if network/key is unavailable.
6. Check bill shows only final delivery fee; test same-as-delivery checked and
   unchecked; choose COD or Card; place order. Confirm:
   - success screen shows `TRK####` and Pending;
   - cart cleared; Back cannot return to checkout;
   - `orders/{id}` has calculated fee, pending status, no card fields;
   - My Orders lists it live.
7. Rider signup from login screen → pending screen; admin sees application →
   approve; rider app switches to rider panel live.
8. Rider accepts available order → order becomes assigned; customer My Orders
   shows Assigned and rider name (no phone). Try a second rider: claim rejected.
9. Rider **Unable to deliver** with reason → order returns to pending, attempt
   logged, blocked rider no longer sees it; second rider can accept. Mark
   delivered → customer sees Delivered; admin sees closed order.
10. Admin orders: assign/reassign/unassign a pending/assigned order; cancel an
    order and confirm customer status Cancelled. Disable a rider and confirm the
    rider app shows Account disabled; send password reset email.
11. Reject a rider application; rider sees rejected screen; edit/reapply; admin
    sees pending again.
12. Submit a complaint as customer; admin marks resolved; verify filter.
13. Logout and log in as another account; confirm cart/checkout state is empty.

## Documentation

- [Firebase setup and troubleshooting](docs/FIREBASE_SETUP.md)
- [Requirements changelog](docs/REQUIREMENTS_CHANGELOG.md)
- [Viva cheat sheet](docs/VIVA_CHEATSHEET.md)
