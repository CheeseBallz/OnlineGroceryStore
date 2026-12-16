# Online Grocery Store (Flutter)

Android port of the CS-281 Mobile Computing C++ console project **Online Grocery
Store**. The app covers the four required modules:

- **Account** — sign-up, login, password recovery, change password, profile, logout
- **Cart** — 20-item catalog, search, add, duplicate merge, remove, totals
- **Billing / Support** — bill summary, payment choice, complaints, FAQ, rating
- **Shipment** — delivery/billing addresses, distance, tracking ID, locked order

It uses **Flutter + Provider**, **Firebase Authentication (email/password)** and
**Cloud Firestore**. The UI is plain Material 3 with no custom animation,
maps, admin screens or order history.

## Current status

- `flutter analyze`: **No issues found**
- `flutter test`: **49 tests passed** (48 unit tests + 1 widget checkout flow)
- Firebase project configured for Android: `onlicerystore-7862c`
- Firestore security rules are in `firestore.rules`; publish them before the demo
- Manual Android run is still required on a machine with the Android SDK/emulator
  (this workspace did not have one)

## Current pricing rules

These replace the old loyalty/discount/distance-fee rules:

| Rule | Value |
|---|---|
| Loyalty points | Removed entirely |
| Discount | Removed entirely |
| Delivery fee | **Flat Rs. 500.00 for every order** |
| Distance | Still required (> 0 km) and saved as `distanceKm`, but does not affect the fee |

```text
lineTotal   = round2(unitPrice × quantity)
subtotal    = round2(Σ lineTotal)
deliveryFee = 500.00
total       = round2(subtotal + deliveryFee)
```

`PricingService` is the single source of truth for the cart, checkout bill and
saved order. It is pure Dart and has no Flutter/Firebase imports.

See [docs/REQUIREMENTS_CHANGELOG.md](docs/REQUIREMENTS_CHANGELOG.md) for the
full change history.

## Feature checklist

### Account

- Email/password sign-up with full name and username.
- Profile document written to `users/{uid}` immediately after account creation.
- If the profile write fails, the half-created Auth user is deleted (rollback).
- Password rule: at least 6 characters, at least one digit, and at least one of
  `! @ # $ % &`.
- Login with friendly errors; three failed attempts trigger a 30-second
  cooldown with a live countdown and attempts-left message.
- Password recovery always shows the generic message:
  *“If an account exists for this email, a reset link has been sent.”*
  Existing passwords are never retrieved or displayed.
- Change password requires the old password (Firebase reauthentication) and
  handles wrong old password / `requires-recent-login`.
- Profile screen loads name, email and username from Firestore.
- Cart and checkout state are cleared on logout.

### Cart

- Exactly 20 hardcoded products in `lib/data/catalog.dart`; no product writes to
  Firestore.
- Search is trimmed, case-insensitive and uses `contains` on the product name.
- Add from menu browses all 20 products.
- Quantity must be greater than 0, at most 100, and have at most 2 decimal
  places. A duplicate add asks **“Already in cart … Add more?”** and merges into
  the existing line. A merged line cannot exceed 100.
- Removing an item asks for confirmation. Tapping a cart line is the remove
  action.
- Cart shows subtotal, flat Rs. 500 delivery fee and total.
- No loyalty-points state or UI anywhere.

### Billing / Support

- Checkout bill summary uses the same `PricingService` values as the cart.
- Payment is **Cash on Delivery** or **Card (simulated)**; there is no default
  payment method.
- Card fields: 16-digit number, 4-digit PIN, 3-digit CVV, all obscured and
  digits-only. Card values live only in the payment form controllers. They are
  never stored, logged or included in the order. Only `paymentMethod`
  (`cod` / `card`) is saved.
- Complaints/queries are non-empty, at most 100 characters, and written to the
  `complaints` collection.
- FAQ contains three Q&As plus the flat-fee note.
- Rating accepts 1–5 stars and only shows a thank-you message; nothing is stored.

### Shipment / order

- Checkout flow: **addresses + distance → bill summary → payment → place order**.
- Billing address can be copied from the delivery address with a checkbox.
- One auto-ID document is written to `orders` with:
  - `trackingId` = `TRK` + 4 random digits
  - `status` = `"locked"`
  - `createdAt` = `FieldValue.serverTimestamp()` (server time, not device time)
- Order placement has a 15-second timeout, a loading state and a **Retry**
  action on failure.
- The cart is cleared **only after** the write succeeds.
- Navigation uses `pushNamedAndRemoveUntil`, so Back cannot return to checkout.
- Success screen shows the tracking ID and the text **“Order is now LOCKED”**.

## Architecture

```text
lib/
  main.dart                 Firebase init + MultiProvider + MaterialApp
  app_routes.dart           named routes / onGenerateRoute
  firebase_options.dart     generated FlutterFire options
  data/
    catalog.dart            20 hardcoded products
  models/
    product.dart
    cart_item.dart
    user_profile.dart
    order.dart              Order + OrderItem toMap/fromMap
  services/
    auth_service.dart       abstract AuthService, AuthUser, AuthFailure
    firebase_auth_service.dart
    pricing_service.dart     pure Dart pricing
    order_service.dart       abstract OrderService + Firestore implementation
    complaint_service.dart   abstract ComplaintService + Firestore implementation
  providers/
    auth_provider.dart      session, failed attempts, cooldown, auth actions
    cart_provider.dart      in-memory cart, totals, logout reset
    checkout_provider.dart  form state, order build, 15 s write
  screens/
    auth_gate.dart          loading / login / account menu
    login.dart
    signup.dart
    recover_password.dart
    change_password.dart
    profile.dart
    account_menu.dart
    store_menu.dart
    search_add.dart
    menu_add.dart
    cart.dart
    checkout.dart           3-step flow
    order_success.dart
    support.dart
  utils/
    validators.dart
    formatters.dart
  widgets/
    add_to_cart_dialog.dart
    cart_badge_button.dart
    product_tile.dart
test/
  pricing_service_test.dart
  validators_test.dart
  catalog_test.dart
  cart_provider_test.dart
  auth_provider_test.dart
  checkout_provider_test.dart
  checkout_flow_test.dart
  order_service_test.dart
```

### Provider graph

```text
AuthService ────────> AuthProvider ──────> AuthGate
                              │
                              ├── ChangeNotifierProxyProvider ──> CartProvider
                              │        (PricingService)            reset on logout
                              │
                              └── ChangeNotifierProxyProvider ──> CheckoutProvider
                                       (OrderService + PricingService)
                                                                   reset on logout

OrderService ─────────> CheckoutProvider
ComplaintService ─────> SupportScreen
PricingService ───────> CartProvider, CheckoutProvider, bill screens
```

- `AuthProvider` subscribes to `authStateChanges` **once**, in its constructor.
- Notifiers receive services through constructors and never import Firebase
  directly.
- `CartProvider` and `CheckoutProvider` are created by
  `ChangeNotifierProxyProvider` and clear their state when the user logs out or
  changes account.
- `AuthProvider` counts failed sign-ins, starts the injectable 30-second
  cooldown, blocks attempts during it and resets on success/expiry.

### Why the abstractions

`AuthService`, `OrderService` and `ComplaintService` are interfaces so unit tests
can use fakes. The real implementations (`FirebaseAuthService`,
`FirestoreOrderService`, `FirestoreComplaintService`) are the only places that
talk to Firebase Auth/Firestore for those responsibilities. This keeps the
providers testable and makes the dependency direction explicit.

## Firestore data model

### `users/{uid}`

| Field | Type | Notes |
|---|---|---|
| `name` | string | trimmed at sign-up |
| `email` | string | trimmed at sign-up |
| `username` | string | profile field; login uses email |
| `createdAt` | timestamp | server timestamp |

### `orders/{autoId}`

| Field | Type | Notes |
|---|---|---|
| `uid` | string | must match the signed-in user |
| `items` | array of maps | `{name, qty, unit, unitPrice, lineTotal}` |
| `subtotal` | number | from `PricingService` |
| `deliveryFee` | number | always `500` |
| `total` | number | `round2(subtotal + 500)` |
| `paymentMethod` | string | only `cod` or `card` |
| `deliveryAddress` | string | |
| `billingAddress` | string | resolved billing address |
| `distanceKm` | number | saved, does not affect fee |
| `trackingId` | string | `TRK` + 4 digits |
| `status` | string | always `locked` |
| `createdAt` | timestamp | server timestamp |

There is **no** `discount` field, no loyalty field and no card number/PIN/CVV.

### `complaints/{autoId}`

| Field | Type | Notes |
|---|---|---|
| `uid` | string | must match the signed-in user |
| `text` | string | trimmed, 1–100 characters |
| `createdAt` | timestamp | server timestamp |

### Security rules summary

`firestore.rules` enforces:

- `users/{uid}`: owner-only read/create/update; delete denied.
- `orders/{id}`: owner-only create with `uid == request.auth.uid` and
  `status == 'locked'`; owner-only read; update/delete denied.
- `complaints/{id}`: owner-only create with matching `uid` and text 1–100
  characters; client read/update/delete denied.
- Everything else denied.

Totals are computed on the client for this course project, so the rules verify
ownership and the locked status but **do not** verify prices. A production store
would recompute the bill in a trusted backend.

## Validation rules

| Input | Rule |
|---|---|
| Email | simple `name@domain.tld` pattern |
| Password | ≥ 6 chars, ≥ 1 digit, ≥ 1 of `! @ # $ % &` |
| Card number | exactly 16 digits |
| Card PIN | exactly 4 digits |
| CVV | exactly 3 digits |
| Quantity | > 0, ≤ 100, at most 2 decimals |
| Address | trimmed, at least 5 characters |
| Distance | number > 0 km |
| Complaint | trimmed, 1–100 characters |

## Setup and run

### 1. Prerequisites

- Flutter SDK (this project was checked with Flutter 3.47.7 / Dart 3.13.5)
- Android SDK + emulator or a physical Android phone
- Internet access for Firebase

### 2. Install packages

```powershell
flutter pub get
```

Firebase is already connected in this workspace:

- `lib/firebase_options.dart` (project `onlicerystore-7862c`)
- `android/app/google-services.json`
- Google Services Gradle plugin applied

If you reconfigure Firebase on another machine, follow
[docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md).

### 3. Publish Firestore rules (required once)

The repository rules are ready, but the Firebase project must have them
published. Either use the Firebase Console (**Firestore Database → Rules**, paste
`firestore.rules`, **Publish**) or CLI:

```powershell
firebase login
firebase deploy --only firestore
```

`.firebaserc` already points at `onlicerystore-7862c`, so `firebase use --add` is
not needed. If the Firebase CLI is not installed on this machine, use the
Console option.

Also confirm **Authentication → Sign-in method → Email/Password** is enabled.

### 4. Run on Android

```powershell
flutter devices
flutter run -d <device-id>
```

There is no admin/support-desk UI. Complaints can be inspected in the Firebase
Console after submission.

## Tests

```powershell
flutter analyze
flutter test
```

The suite uses fakes and never touches real Firebase:

| Test file | Covers |
|---|---|
| `pricing_service_test.dart` | line totals, subtotal, flat Rs. 500, rounding, empty cart |
| `validators_test.dart` | password, email, card/PIN/CVV, quantity, address, distance, complaint |
| `catalog_test.dart` | exactly 20 unique, valid catalog items |
| `cart_provider_test.dart` | add, duplicate merge, 100 cap, remove, clear, logout/account reset |
| `auth_provider_test.dart` | fake `AuthService`, failed attempts, 3-attempt cooldown, expiry, success reset, generic recovery |
| `checkout_provider_test.dart` | order build, flat fee, TRK ID, same-as-delivery, failure/retry state, no payment method |
| `checkout_flow_test.dart` | widget flow: addresses → bill → payment → success, order saved, cart cleared |
| `order_service_test.dart` | `FakeFirebaseFirestore`, one document, locked status, server timestamp, no card fields |

`firebase_auth_mocks` is included in `dev_dependencies`; the current auth test
uses a hand-written fake `AuthService` so it also verifies the provider's
service boundary.

## C++ module → Flutter mapping

| C++ module / concept | Flutter implementation |
|---|---|
| Account registration/login/password screens | `LoginScreen`, `SignupScreen`, `RecoverPasswordScreen`, `ChangePasswordScreen`, `ProfileScreen`, `AccountMenuScreen`; `AuthProvider` + `FirebaseAuthService` |
| Account record | `users/{uid}` document with `name`, `email`, `username`, `createdAt` |
| Cart menu: search, add, remove, view | `StoreMenuScreen`, `SearchAddScreen`, `MenuAddScreen`, `CartScreen`; `CartProvider` + `AddToCartDialog` |
| Hardcoded product list | `lib/data/catalog.dart` (20 `Product` objects) |
| Billing summary / payment | `CheckoutScreen` step 2–3, `CheckoutProvider`, `PricingService` |
| Support complaint / FAQ / rating | `SupportScreen`, `ComplaintService` |
| Shipment address/distance | `CheckoutScreen` step 1, `distanceKm` in the order |
| Locked order / tracking / timestamp | `Order`, `FirestoreOrderService`, `OrderSuccessScreen`, rules |
| Console “back” navigation | `Navigator`, named routes, `PopScope` for checkout steps, `pushNamedAndRemoveUntil` after ordering |

## Known limitations and assumptions

- **Client-side totals.** Firestore rules cannot verify the arithmetic; this is
  acceptable for the course scope. A production system needs server-side
  repricing.
- **Simulated card payment.** No payment gateway is integrated. Card fields are
  obscured, validated and discarded; only `cod`/`card` is stored.
- **In-memory cart.** The cart is not persisted across app restarts.
- **Client-side cooldown.** The 3-attempt/30-second cooldown lives in
  `AuthProvider`; restarting the app clears local state. Firebase may also
  apply its own server-side throttling.
- **Timeout ambiguity.** If a Firestore write completes after the 15-second
  timeout, the client may show a failure while the order exists. Retrying could
  create a duplicate. A production app would use an idempotency key.
- **No order history or admin screens** by design.
- **FAQ text is assumed.** The original C++ source was not supplied; the three
  questions and the flat-fee note follow the revised requirements.
- **Sign-up rollback caveat.** If deleting the half-created Auth user fails
  because of a network error, the email may remain registered. The app shows a
  generic profile-write failure.
- **Android run pending.** This workspace had no Android SDK/emulator, so the
  code was verified with `flutter analyze` and unit tests only. Run the demo
  checklist below on a device/emulator.

## Demo checklist

1. Firebase Console: Email/Password enabled; Firestore database exists;
   `firestore.rules` published.
2. `flutter pub get`, `flutter analyze`, `flutter test` — all clean.
3. Create an account; check `users/{uid}` appears with a server timestamp.
4. Try two wrong passwords; confirm attempts-left messages. On the third,
   confirm the 30-second cooldown blocks login and counts down.
5. Request a password reset; confirm only the generic message is shown.
6. Change the password from the profile; confirm the old password is required.
7. Search using different case/spacing, e.g. `  APP  `; confirm “apple” is found
   and a nonsense query shows “Item not found”.
8. Add an item, then add the same item again; confirm the “Add more?” prompt and
   one merged cart line.
9. Remove a line from the cart; confirm the confirmation dialog.
10. Check the cart totals: subtotal + flat Rs. 500.
11. Checkout: fill delivery/billing and distance; review the bill; confirm no
    payment method is selected by default.
12. Pay by COD, place the order, and confirm:
    - success screen shows a `TRK####` ID and “Order is now LOCKED”;
    - Back does not return to checkout;
    - `orders/{autoId}` exists with `status: "locked"`, and a server timestamp;
    - the cart is now empty.
13. Repeat with Card; enter 16/4/3 digits and confirm no card data appears in
    Firestore.
14. Submit a complaint and inspect `complaints/{autoId}`.
15. Open the FAQ, tap a rating star, then logout and login again; confirm the
    cart is empty for the new session.

## Documentation

- [Firebase setup and troubleshooting](docs/FIREBASE_SETUP.md)
- [Requirements changelog](docs/REQUIREMENTS_CHANGELOG.md)
- [Viva cheat sheet](docs/VIVA_CHEATSHEET.md)
