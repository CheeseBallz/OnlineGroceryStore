# Grocery Store

A three-role grocery delivery app for Android built with **Flutter**, **Provider**, **Firebase Authentication**, **Cloud Firestore**, **Cloud Functions**, and **OpenRouteService / OpenStreetMap**.

Customers browse a live catalog, select a delivery location on a map, place Cash on Delivery orders, track them in real time, and submit complaints. Admins manage products, riders, orders, complaints, and analytics. Riders control their availability, claim pending orders while online, and deliver or return orders with a reason.

**Stack:** Flutter 3.47.7 · Dart 3.13.5 · Provider · Firebase Auth / Firestore / FCM · Node.js 22 Cloud Functions · ORS/Pelias + OSM · `geolocator`

## Status

- `flutter analyze --no-pub`: **clean**
- `flutter test --no-pub`: **137 tests passed**
- Firestore security rules: **deployed to `onlicerystore-7862c` on 2026-12-19**
- Release APK: `build/app/outputs/flutter-apk/app-release.apk` (**22.4 MB**, arm64). Built, installed, and launched on an Infinix X6886; login screen verified. Signed-in feature verification on device is pending.
- FCM order-accepted push: implemented; Cloud Function deployment is pending a Firebase **Blaze** plan upgrade.

## Features

### Customer

- Email/password signup and login with a 3-attempt, 30-second cooldown.
- Live Firestore catalog with search, dynamic category styling, generic image placeholder, and active-product filtering.
- In-memory cart with duplicate merge, quantity limits (maximum 100), and subtotal/weight calculation.
- Three-step checkout: delivery details → bill summary → payment.
  - OpenStreetMap picker with pin selection, place search, and current GPS location.
  - Previously saved delivery address reuse.
  - COD preselected; **Card** remains visible but shows an inline unavailable notice and collects no card data.
- Live My Orders view with status and rider name; customer PII stays hidden from unassigned riders.
- Support tab with complaint history, dedicated complaint submission, and a five-question FAQ. No rating section.
- Foreground notification and FCM push when a rider accepts the order (once the Cloud Function is deployed).

### Admin

Admin accounts are created manually in Firebase Console; admin signup is not available.

- Live overview tiles for pending applications, online/active riders, unassigned orders, and unresolved complaints, with deep links to the relevant screens.
- **Products:** add/edit products, set hidden per-unit weight, soft-hide via `active`, search by name/category/unit, and filter by **All / Visible / Hidden**. Products are grouped into collapsible category sections (alphabetical, `Other` last), collapsed by default with counts and visible/hidden summaries, **Expand all / Collapse all**, and search auto-expansion.
- **Riders:** review applications, approve/reject, disable/enable, send password-reset emails, and view **Online / Offline / Disabled** badges.
- **Orders:** search by tracking ID, customer, phone, UID, or rider; counted filters for **All / Unassigned / Pending / Assigned / Delivered / Cancelled**; assign/reassign/unassign/cancel; online-first rider selection with an offline warning that does not block assignment. **Failed delivery attempts** are shown only in admin order details.
- **Complaints:** stable legacy numbering across filters, counted **All / Unresolved / Resolved** pills, full-screen detail page, resolve action, and copy actions for ticket code and customer UID.
- **Analytics:** app-bar hamburger period menu (**Today**, **7 days** default, **30 days**, **All time**) and four tabs: **Overview**, **Sales**, **Deliveries**, **Customers**. Uses existing cached collections only.

### Rider

- Self-signup from the login screen; admin approval required before panel access.
- Three-tab panel: **Available**, **My deliveries**, and **Profile**.
- **Available:** no availability toggle card. Offline riders see **Delivery requests paused** with a **Go online** action and no order summaries. Online riders see sanitized pending-order summaries; customer PII unlocks only after accepting.
- **Profile:** availability switch, live delivery stats from `watchRiderOrders(uid)` (**Delivered**, **Active now**, **Today**, **Avg delivery**, **Distance covered**, **Gross fees**), read-only rider details with masked CNIC, change password, and logout. Gross fees are customer delivery fees, not payouts or earnings.
- Atomic first-rider claim via Firestore transaction; claiming also requires the rider to be approved, active, and online.
- **My deliveries:** compact **Today / Active / Avg time** strip above assigned and delivered history.
- **Deliver:** assigned rider marks the order delivered.
- **Unable to deliver:** requires a trimmed reason (at least 3 characters), returns the order to pending, clears rider fields, and logs a `deliveryAttempts` entry. Legacy `blockedRiderIds` is ignored, so any online rider can claim the returned order.
- Logout attempts to set `isOnline: false` with a 5-second timeout but always signs out even if that write fails.

## Pricing and Delivery Fee

Store location: **33.713806, 73.024694**.

```text
distanceFee    = 100 if road km <= 5
                 200 if road km <= 10
                 300 if road km > 10

weightSurcharge = 0   if total kg <= 5
                  50  if total kg <= 10
                  100 if total kg > 10

itemSurcharge   = 0   if distinct cart lines <= 2
                  25  if distinct cart lines <= 5
                  50  if distinct cart lines > 5

deliveryFee = distanceFee + weightSurcharge + itemSurcharge
total       = round2(subtotal + deliveryFee)
```

- `weightKg` is stored per product and hidden from customer UI; total weight is `Σ(weightKg × qty)`.
- Customers see only the final delivery fee, not the surcharge breakdown or product weights.
- `PricingService` is the single pure-Dart source of truth for cart and order totals.

## Data and Security

### Firestore Collections

| Collection | Purpose / Key Fields |
|---|---|
| `users/{uid}` | Customer/rider profile: `name`, `email`, `username`, `phone`, timestamps. |
| `users/{uid}/devices/{token}` | Owner-only FCM device tokens (`token`, `platform`, `updatedAt`). |
| `roles/{uid}` | Admin-written role: `role` (`admin` or `rider`), `active`. |
| `riderRequests/{uid}` | Application details, `status` (`pending/approved/rejected`), `active`, optional `isOnline`. |
| `products/{id}` | `name`, `price`, `unit`, `category`, hidden `weightKg`, `active`. No stock field. |
| `orders/{id}` | Items, subtotal, fee, total, COD/legacy card method, addresses, distance, tracking ID, status, rider assignment, `deliveryAttempts`, timestamps. |
| `orderPool/{id}` | Sanitized pending-order summaries for rider claiming; no customer PII. |
| `complaints/{id}` | Customer complaint `text` (1–500 chars), stable `ticketCode`, `resolved`, timestamps. |

### Security Rules

`firestore.rules` enforces:

- Owner/admin reads and admin-only role/product/application management.
- Rider applications can be created as pending; approved active riders may update only `isOnline` and `updatedAt`.
- Order creation as own pending order with server timestamps, delivery-fee formula, and 20 km distance cap.
- Rider claims require `status == pending`, `riderId == null`, fewer than 5 attempts, and an approved/active/online rider (`isRiderOnline(uid)`).
- Riders can update only assigned orders for allowed claim/return/deliver transitions; admin transitions are field-restricted.
- `orderPool` documents expose no customer name, phone, addresses, coordinates, or items before claim.
- Complaints are owner-created and admin-resolved; deletes are denied.
- Device tokens are accessible only by their owning user. Everything else is denied by default.

Rules cannot verify item prices or that `subtotal` matches catalog prices because they cannot loop over arbitrary array entries. Client-side totals are acceptable for the course scope; production should reprice through a trusted backend.

## Validation

| Input | Rule |
|---|---|
| Email / password | Valid email pattern; password ≥ 6 chars with a digit and one of `! @ # $ % &`. |
| Phone | Exactly **11 digits** after stripping non-digits; required for checkout and rider signup/reapply. |
| CNIC / license / vehicle | CNIC exactly 13 digits; license ≥ 4 chars; vehicle ≥ 3 chars. |
| Address / complaint / return reason | Address ≥ 5 chars; complaint 1–500 chars; return reason ≥ 3 chars. |
| Quantity / product values | `0 < qty <= 100` with at most 2 decimals; price and weight finite and positive. |

## Architecture

```text
lib/
  models/       Product, Order, Complaint, roles, RiderStats, AdminAnalytics
  services/     Firebase/HTTP services + pure PricingService and validators
  providers/    Auth, Catalog, Cart, Checkout
  screens/      customer/, rider/, admin/, auth and shared flows
  widgets/      shared cards, order details, state views
  theme/        green/mint palette and deterministic category styling
functions/      notifyCustomerOnOrderAssigned (FCM trigger)
test/           fakes + unit and widget tests
```

- `AuthProvider` watches `authStateChanges` once and subscribes to live role/access updates; `AuthGate` routes users only after access is resolved.
- `CatalogProvider`, `CartProvider`, and `CheckoutProvider` use `ChangeNotifierProxyProvider` to react to authentication and reset on logout/account switch.
- Screens depend on abstract services (`AuthService`, `RoleService`, `CatalogService`, `OrderService`, `ComplaintService`, `RouteService`) with Firebase/HTTP implementations and test fakes.
- Product reads and catalog streaming start only after authentication.
- Admin products, orders, riders, complaints, home, and analytics keep their streams in screen state so local search/filter/detail rebuilds do not resubscribe.

## Setup

### Prerequisites

- Flutter SDK (verified with 3.47.7 / Dart 3.13.5)
- Android SDK and a physical device or emulator
- Internet access for Firebase, maps, and routing
- Optional OpenRouteService API key (keyless OSM fallback exists)

### 1. Install and Configure

```powershell
flutter pub get
```

The workspace is already configured for Firebase project **`onlicerystore-7862c`**:

- `lib/firebase_options.dart`
- `android/app/google-services.json`
- Google Services Gradle plugin applied
- `.firebaserc` pointing at the project

For a fresh Firebase project, regenerate `lib/firebase_options.dart` and `android/app/google-services.json`, then enable Email/Password and deploy `firestore.rules`.

Enable **Authentication → Sign-in method → Email/Password**. Firestore rules are already deployed; after editing rules, redeploy:

```powershell
npx --yes firebase-tools deploy --only firestore:rules --project onlicerystore-7862c
```

### 2. Bootstrap Admin (Once)

Admin is never created through signup.

1. In Firebase Console → **Authentication → Users**, create the admin email/password user.
2. Copy its UID.
3. In Firestore, create `roles/{uid}` with `role: "admin"` and `active: true`.
4. Sign in with that account; the app routes to the admin panel.

### 3. Add Products

Sign in as admin → **Products**. The catalog starts empty with no seed action. Use **Add product** to create items manually (`name`, `price`, `unit`, `category`, optional description/image URL, hidden `weightKg`), then edit or hide them as needed.

### 4. Run

```powershell
flutter devices
flutter run -d <device-id> --dart-define=ORS_API_KEY=<your-ors-key>
```

Without `ORS_API_KEY`, the app falls back to keyless OSRM routing and Nominatim search/reverse geocoding. Do not commit the key; rotate it after the demo. Map routing failures show a **Retry** state and block checkout rather than guessing a fee.

### 5. Optional FCM Push Deployment

Push notifications require upgrading `onlicerystore-7862c` to the **Blaze** plan, then:

```powershell
cd functions
npm install
cd ..
firebase deploy --only functions --project onlicerystore-7862c
```

The function `notifyCustomerOnOrderAssigned` sends an FCM notification when an order becomes `assigned` and prunes invalid tokens. In-app order tracking works without it.

## Testing and Build

```powershell
flutter analyze
flutter test
flutter build apk --release --target-platform android-arm64
```

The test suite uses fakes and never touches production Firebase. It covers pricing, validation, category styling, cart/auth/checkout providers, order lifecycle and rider claims, role/availability rules, rider stats, analytics, complaints, and widget flows for customer checkout/shell, rider panel, and admin panel.

## Known Limitations

- Client-side totals and item prices are trusted by rules; production should reprice server-side.
- Hidden product weight is UI-level only; authenticated clients can read `products.weightKg`.
- Checkout is COD-only. Legacy `"card"` records remain readable, but no card data is collected or processed.
- Cart is in memory; login cooldown is client-side and clears on restart.
- A 15-second Firestore write timeout can leave ambiguity if the write completes after timeout; retry could duplicate an order.
- ORS key is embedded in client builds via `--dart-define`; public OSM tiles are used for demo purposes.
- Older v1 orders with `status: "locked"` are not migrated and stay outside the rider pool.
- Admin bootstrap is manual in Firebase Console; product and rider images are not uploadable.
- FCM push remains undeployed until the project moves to Blaze.
- Device verification of the newest release build is limited to launch/login; signed-in feature walkthrough is pending.

## Quick Demo Path

1. **Admin:** sign in, add several products across categories, expand/collapse groups, search, and filter visibility.
2. **Customer:** sign up, add items to cart, choose a map location, verify COD-only checkout and saved-address reuse, and place an order.
3. **Rider:** apply from login, get admin approval, observe offline **Delivery requests paused** with no toggle card, go online via **Go online** or **Profile** switch, claim and deliver/return an order.
4. **Admin orders:** assign/reassign, test the offline-rider warning, and verify **Failed delivery attempts** appears only in admin order details.
5. **Complaints & analytics:** submit a complaint as customer, resolve/copy details as admin, then inspect Analytics periods and tabs.
6. **Logout:** confirm cart/checkout reset and the device token is removed.
