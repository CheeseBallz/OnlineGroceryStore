# Viva cheat sheet

## 60-second project pitch

> “Online Grocery Store is an Android Flutter port of the CS-281 C++ console
> project. It has four modules: Account, Cart, Billing/Support and Shipment.
> State is managed with Provider and `ChangeNotifier`. Firebase Authentication
> handles email/password login, and Cloud Firestore stores profiles, locked
> orders and complaints. Prices come from one pure-Dart `PricingService`:
> subtotal plus a flat Rs. 500 delivery fee, with no loyalty points and no
> discount. Checkout is three steps, card data is never stored, and the order is
> saved once as a locked document with a `TRK####` tracking ID and a server
> timestamp. The code is analyzer-clean and has 49 tests (48 unit tests plus a
> widget checkout flow) using fake services/Firestore.”

## Two-minute demo path

1. **Sign up** → show `users/{uid}` in Firestore.
2. **Wrong password twice** → show attempts left; third failure → 30 s cooldown.
3. **Forgot password** → show the generic “if an account exists” message.
4. **Change password** → wrong old password rejected; correct old password works.
5. **Search “  APP ”** → finds `apple` case-insensitively; search gibberish →
   “Item not found”.
6. **Add apple twice** → “Already in cart … Add more?” → one merged cart line.
7. **Cart** → tap line → confirmation → remove.
8. **Checkout** → addresses + distance → bill summary (flat Rs. 500) → choose
   COD or Card. Point out that no payment method is selected by default.
9. **Place order** → `TRK####`, “Order is now LOCKED”, cart empty, Back does not
   return to checkout; show the order document in Firestore.
10. **Support** → submit complaint (show `complaints` document), open FAQ, tap a
    rating star (thank-you only, nothing stored).

## Architecture questions

### Why Provider?

The app has shared state used by several screens: the auth session, the cart and
checkout. `ChangeNotifier` + `Provider` is the approach taught in the course,
avoids prop-drilling, and is lighter than a full framework. The providers expose
immutable getters and action methods; screens use `watch` to rebuild and `read`
for callbacks.

### What is `ChangeNotifierProxyProvider` used for?

It lets `CartProvider` and `CheckoutProvider` react to `AuthProvider`:

- when a user logs in/out or changes account, the proxy’s `update` runs;
- the provider clears its state on logout/account switch, so the next user never
  sees the previous user’s cart or checkout data.

Both proxy providers receive their services through their constructors.

### Why abstract `AuthService`, `OrderService` and `ComplaintService`?

Dependency inversion. Providers depend on interfaces, not Firebase. Unit tests
inject fakes (`FakeAuthService`, `FakeOrderService`), and production passes
`FirebaseAuthService` / `FirestoreOrderService` / `FirestoreComplaintService`.
This also keeps all Firebase-specific error mapping in the service layer.

### Do notifiers import Firebase?

No. `AuthProvider`, `CartProvider` and `CheckoutProvider` import only Flutter
foundation, models and service interfaces. Firebase imports are confined to
`main.dart`, the Firebase service implementations, and model `fromMap` helpers
that parse Firestore `Timestamp`s.

### How does `AuthGate` work?

`AuthGate` watches `AuthProvider.status`:

- `loading` → spinner (initial stream state)
- `authenticated` → account menu
- `unauthenticated` → login screen

`AuthProvider` subscribes to `authStateChanges` exactly once in its constructor,
not in `build`.

### Why is `PricingService` pure Dart?

It is the single source of truth for line totals, subtotal, the flat fee and the
final total. The cart screen, checkout bill and saved order all call it, so the
displayed total and stored total cannot diverge. Keeping it free of Flutter and
Firebase makes it fast and easy to unit-test.

### How is the C++ flow mapped to screens?

| C++ module | Flutter flow |
|---|---|
| Account | login/signup/recover/change/profile/logout |
| Cart | store menu → search/menu → add dialog → cart → remove |
| Billing/Support | checkout bill/payment + support screen |
| Shipment | addresses/distance → locked order → success screen |

### Why are routes named?

`AppRoutes.onGenerateRoute` centralizes navigation. Named routes make the
checkout/order-success flow explicit and keep screen code independent of
constructor wiring. The home route is `AuthGate`; other screens are pushed.

## Security and authentication questions

### How does the three-attempt cooldown work?

`AuthProvider` increments `failedAttempts` after each failed sign-in. On the
third failure it sets a 30-second cooldown, starts a periodic timer and rejects
further login calls while the cooldown is active. The screen shows the remaining
seconds and disables the Login button. A successful login or cooldown expiry
resets the counter. The durations are constructor-injectable so tests use
milliseconds instead of waiting 30 seconds.

### Why is the cooldown client-side?

It is a UX measure, not a security boundary. A user could restart the app and
lose local cooldown state; Firebase also has its own server-side throttling. A
production system would enforce per-account/IP throttling on a trusted backend.

### How does password recovery avoid email enumeration?

The app validates the email format, calls Firebase, and then always shows:

> “If an account exists for this email, a reset link has been sent.”

If Firebase returns `user-not-found` (possible when email-enumeration protection
is off), `AuthProvider` treats it as success and shows the same message. The app
never reads, displays or retrieves the existing password.

### How does change password work?

1. The user enters the old password and the new password twice.
2. `FirebaseAuthService` builds an `EmailAuthProvider.credential` from the
   current email and old password.
3. It calls `reauthenticateWithCredential` before `updatePassword`.
4. Wrong old password and `requires-recent-login` are mapped to friendly
   messages.
5. The new password must follow the same ≥6 chars / digit / special rule.

### What happens if the profile write fails during sign-up?

The Auth user is created first, then `users/{uid}` is written. If that Firestore
write fails, the service deletes the newly created Auth user and reports a
generic failure, so the email is not left attached to a half-created account.
The known caveat is that the rollback delete itself could fail on a network
error.

### What do the Firestore rules enforce?

- Profiles: authenticated owner only; no client delete.
- Orders: create only for the signed-in user with `status == 'locked'`;
  owner-only read; **no update/delete**.
- Complaints: create only for the signed-in user with text of 1–100 chars;
  clients cannot read them.
- Everything else denied.

## Order / checkout questions

### Why is the order status `locked`?

It is the required shipment state and makes the order immutable from the client:
the app writes `locked` once, and the rules deny all client updates/deletes. The
success screen explicitly says “Order is now LOCKED”. The Firebase Admin SDK
could still change it, as expected for trusted staff tooling.

### Why `FieldValue.serverTimestamp()`?

The device clock can be wrong or manipulated. The server timestamp records when
Firestore accepted the order. The client model’s local `DateTime` is only for the
success screen; `Order.toMap()` intentionally omits `createdAt`, and
`FirestoreOrderService` adds the server timestamp.

### Why `add()` instead of a client-generated order ID?

`add()` creates one auto-ID document per order, matches the required schema and
avoids client ID collisions. The visible tracking ID (`TRK` + 4 random digits) is
separate and is not used as the Firestore document ID.

### How is Back prevented from returning to checkout?

After a successful write:

```dart
Navigator.pushNamedAndRemoveUntil(
  context,
  AppRoutes.orderSuccess,
  (route) => route.isFirst,
  arguments: order,
);
```

This preserves only the first route (`AuthGate`) and removes the store, cart and
checkout routes. Back from the success screen goes to the account menu, not
checkout.

### When is the cart cleared?

`CheckoutProvider.placeOrder` returns a non-null `Order` only after
`OrderService.placeOrder` completes successfully. The checkout screen then:

1. clears the cart,
2. navigates to the success screen.

On failure or timeout, the cart and form remain so the user can retry.

### What happens on a timeout or failure?

The service applies a 15-second timeout and maps timeout/Firestore failures to a
friendly `OrderFailure`. The screen shows a SnackBar with a **Retry** action.
`isPlacingOrder` disables the button and shows a spinner while the write is in
flight.

Known limitation: if the server commits after the client times out, retrying can
create a duplicate order. A production app would use idempotency keys.

### Why is there no default payment method?

The requirement says the user must choose. `CheckoutProvider.paymentMethod`
starts as `null`, the ChoiceChips are unselected, and placing the order without a
selection shows “Please choose a payment method.”

### Are card details stored?

No. Card number, PIN and CVV exist only in `TextEditingController`s inside
`CheckoutScreen`. They are obscured, digits-only, validated for 16/4/3 digits and
discarded with the screen. The `Order` model has only `paymentMethod`
(`cod`/`card`). No print/log statement includes card data. The order-service test
also asserts that no card/PIN/CVV keys reach Firestore.

## Cart questions

### How does duplicate handling work?

`CartProvider.addItem` looks up the line by product name. If it exists, the UI
first asks “Already in cart … Add more?”. If confirmed, a quantity dialog opens
and the new quantity is merged into the existing line. `CartProvider` returns
`false` if the merged quantity would exceed 100, leaving the cart unchanged.

### How does search work?

The query is trimmed and lowercased, then compared with
`product.name.toLowerCase().contains(query)`. It is a case-insensitive
“contains” search over the 20 hardcoded names. An empty query shows a prompt; no
match shows “Item not found”.

### Why is quantity limited to 2 decimals and 100?

The requirements specify positive decimal quantities with at most two decimal
places and a maximum of 100 for one line. The validator checks the format, then
parses and checks the numeric range.

### Why no loyalty points or discount?

The revised requirements removed both. The cart/provider/cart UI have no loyalty
state, and `PricingService`/`Order` have no discount field. The FAQ note reflects
the same rule. See `docs/REQUIREMENTS_CHANGELOG.md`.

### What happens if the cart is empty at “Checkout”?

The store menu checks `CartProvider.isEmpty` and shows a SnackBar instead of
opening checkout. The checkout bill step also handles an empty cart defensively.
The provider rejects an empty item list before writing anything.

## Firestore data model recall

```text
users/{uid}
  name, email, username, createdAt(server)

orders/{autoId}
  uid, items[{name, qty, unit, unitPrice, lineTotal}],
  subtotal, deliveryFee(500), total,
  paymentMethod("cod"|"card"),
  deliveryAddress, billingAddress, distanceKm,
  trackingId("TRK" + 4 digits), status("locked"),
  createdAt(server)

complaints/{autoId}
  uid, text(1..100), createdAt(server)
```

## Tricky examiner questions

**“Can a user read another user’s order?”**
No — rules require `resource.data.uid == request.auth.uid` for reads.

**“Can a user edit a saved order?”**
No — client updates and deletes are denied by the rules.

**“Can a malicious client send a wrong total?”**
Yes, in principle. Rules enforce ownership/status but not the prices. That is a
documented limitation; a production backend would recompute the bill.

**“Why not store the cart in Firestore?”**
Out of scope; the requirement calls for an in-memory cart, and it is cleared on
logout. Storing it would add cross-device sync and conflict handling.

**“Why is distance still asked for if the fee is flat?”**
It is shipment information saved as `distanceKm`. Only the fee calculation was
changed by the revised requirements.

**“Why does the app still work if Firebase is temporarily down?”**
Login/order/complaint writes fail with friendly SnackBars and can be retried, but
the app does not have offline-first cart/order behavior.

**“Why no order-history screen?”**
Explicitly out of scope. The success screen shows the current order; order
documents remain available in the console.

**“Why so many tests for a small app?”**
The critical logic is testable without a device: pricing, validators, cart,
cooldown and the order document shape. The tests use fakes, so they run fast and
do not require Firebase.

**“What was the hardest part?”**
Keeping the displayed bill and the stored order consistent (one pricing service),
and making auth/cart/checkout reset correctly through proxy providers without
letting notifiers depend on Firebase.

**“What would you add with more time?”**
Idempotent order IDs, server-side repricing, persisted cart, offline support,
admin complaint viewer, order history and real payment integration.

## Commands to remember

```powershell
flutter pub get
flutter analyze
flutter test
flutter run -d <device-id>

firebase login
# .firebaserc already selects onlicerystore-7862c; use --add only for another project
firebase use --add
firebase deploy --only firestore
```

## Last-minute checklist

- [ ] Firebase Email/Password provider is enabled.
- [ ] `firestore.rules` is published (production-mode default rules deny writes).
- [ ] Emulator/phone has internet.
- [ ] Demo account exists (or sign up live).
- [ ] Open the Firebase Console in another tab to show `users`, `orders`,
      `complaints`.
- [ ] Have the cart/checkout path and one support submission ready.
- [ ] Know the pricing line: **subtotal + flat Rs. 500, no loyalty, no discount**.
- [ ] Know the order line: **one auto-ID doc, `TRK####`, `locked`, server time,
      cart cleared only after success, Back cannot return to checkout**.
