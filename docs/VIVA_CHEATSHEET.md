# Viva cheat sheet

## 60-second project pitch

> “Online Grocery Store is a three-role Android Flutter app built from the CS-281
> C++ console project. Customers sign up normally, browse a live Firestore catalog,
> pick a delivery location with map search/current GPS or a pin, and checkout with COD
> or simulated card. Admins are predefined in the Firebase Console and manage products,
> rider applications, approved riders, all orders and numbered complaints. Riders
> self-sign up from the login screen, wait for admin approval, atomically claim pending
> orders, deliver them, or return them with a reason; returned orders are available
> again to every rider, including the returner.
>
> State uses Provider and `ChangeNotifier`; the customer shell has a floating
> glassmorphic bottom nav with a squash/stretch knob. Firebase Authentication handles
> email/password login and Cloud Firestore stores profiles, roles, rider requests,
> products, orders, complaints and FCM device tokens. One pure-Dart `PricingService`
> computes the bill: ORS road-distance tier (Rs. 100/200/300) plus hidden weight
> surcharge (Rs. 0/50/100) plus hidden distinct-line surcharge (Rs. 0/25/50).
> Customers see only the final delivery fee. Firestore rules enforce roles, ownership
> and rider claim/return/deliver transitions. A Cloud Function sends an FCM push when
> a rider accepts an order; it requires Blaze billing to deploy (rules are deployed,
> function code is ready). The code is analyzer-clean and has 93 passing tests using
> fakes.”

## Three-minute demo path

### Customer

1. **Sign up** → show `users/{uid}` in Firestore (no `roles` document created).
2. **Wrong password twice** → attempts left; third failure → 30 s cooldown.
3. **Forgot password** → generic “if an account exists” message.
4. **Profile** → add phone (exactly 11 digits, digits only); note it can be added later
   but is required before checkout. Check the Notifications card (On / Turn on /
   Settings). Confirm the delivery-address row/edit action is gone; delivery is set in
   checkout (and saved back so Home's \"Deliver to\" updates after checkout returns). Swipe
   left/right between tabs and confirm the floating nav knob follows; tap a tab and
   confirm the page animates. Overscroll at the first/last tab edge bounces back without
   switching tabs; Home replays its top-down reveal and Profile replays its staged
   container-then-content entrance on return. On order success, the check badge pops in,
   then pulses once with a single fading ring.
5. **Search “  APP ”** → finds `apple` case-insensitively; gibberish → “Item not found”.
6. **Add apple twice** → “Already in cart … Add more?” → one merged line. Remove one line
   with confirmation.
7. **Checkout** → 11-digit phone + map picker (tap pin, **Use current location**, or
   search a place by name) → **Use this location** calls ORS/Nominatim for address and
   road distance → edit address if needed → billing same-as-delivery checked/unchecked →
   with it unchecked and billing blank, tap **Review bill** to see the page scroll to and
   double-blink the checkbox → bill (final delivery fee only) → choose COD or Card (no
   default) → place order.
8. **Success** → `TRK####`, Pending, cart empty, Back does not return to checkout; show
   the `orders/{id}` document in Firestore (no card/PIN/CVV fields).
9. **My Orders** → live list and live detail; status updates as rider/admin acts; rider
   name visible, rider phone absent. When a rider accepts and the Cloud Function is
   deployed, the customer receives the FCM “Rider accepted your order” notification.
10. **Support** → submit complaint (show `complaints` document), open FAQ. The old
    “Rate your experience” rating section is removed.

### Admin

1. Sign in with the predefined admin account → admin panel (because
   `roles/{adminUid}` has `role: "admin"`, `active: true`).
2. **Products** → seed starter catalog if empty → edit price/unit/category/hidden
   `weightKg` → toggle active to hide a product (soft delete, no stock counts).
3. **Rider applications** → show a pending rider → approve; or reject and later see the
   rider reapply.
4. **Approved riders** → disable/enable a rider, send password-reset email.
5. **Orders** → view all orders, assign/reassign an active approved rider, unassign,
   cancel a pending/assigned order.
6. **Complaints** → complaints are numbered `#1`, `#2`, … in the displayed/filtered
   list; tap one to open its independent full-screen detail page, then **Mark resolved**.
   Toggle unresolved-only and note numbering follows the displayed list.

### Rider

1. From login screen tap rider signup → name, email, 11-digit phone, password, CNIC,
   license, vehicle number (no photo) → pending screen; phone validation also applies
   on reapply.
2. Admin approves → rider app switches to rider panel live without logout.
3. **Available** → full order details → Accept → order becomes assigned; a second rider
   cannot claim it. Customer receives the FCM push if the function is deployed.
4. **Unable to deliver** → reason required → order returns to pending, attempt logged
   in `deliveryAttempts`; `blockedRiderIds` is legacy and ignored, so the order appears
   in Available again for the same rider and every other rider.
5. **Mark delivered** → customer sees Delivered; admin sees closed order.
6. Admin disables rider → rider sees Account disabled live.

## Architecture questions

### Why Provider?

Shared state spans screens: auth/role session, live catalog, cart and checkout.
`ChangeNotifier` + `Provider` is the course approach, avoids prop-drilling, and is
lighter than a full framework. Screens use `watch` to rebuild and `read` for callbacks.
Services are injected through constructors.

### What is `ChangeNotifierProxyProvider` used for?

It lets `CatalogProvider`, `CartProvider` and `CheckoutProvider` react to `AuthProvider`:

- `CatalogProvider` starts the Firestore active-product stream only after a user exists
  (product reads require authentication) and cancels it on logout.
- `CartProvider` and `CheckoutProvider` reset on logout/account switch so the next user
  never sees the previous user's cart or checkout data.

All proxy providers receive their services through constructors and do not import
Firebase.

### Why abstract the services?

Dependency inversion and testability. Providers/screens depend on interfaces
(`AuthService`, `RoleService`, `CatalogService`, `OrderService`, `ComplaintService`,
`RouteService`, `LocationService`), while production passes `FirebaseAuthService`,
`FirestoreRoleService`, `FirestoreCatalogService`, `FirestoreOrderService`,
`FirestoreComplaintService`, `OrsRouteService`/`OsmRouteService`, and
`GeolocatorLocationService`. `NotificationService` wraps FCM + local notifications.
Tests inject fakes and never touch real Firebase. Firebase/HTTP error mapping lives in
the service layer. The only backend function is `functions/index.js`
(`notifyCustomerOnOrderAssigned`, FCM push on rider assignment).

### Do notifiers import Firebase?

No. `AuthProvider`, `CatalogProvider`, `CartProvider`, `CheckoutProvider` import Flutter
foundation, models and service interfaces. Firebase imports are in `main.dart`, service
implementations, and model `fromMap` helpers that parse Firestore `Timestamp`s.

### How does `AuthGate` work?

`AuthGate` watches `AuthProvider`:

- `loading` → spinner (initial auth stream or waiting for role/access resolution)
- `unauthenticated` → login screen
- `authenticated` + `access == null` → spinner (prevents flashing the wrong role shell)
- `access.isDisabled` → disabled screen
- `access.isAdmin` → admin panel
- `access.isPendingRider` → pending rider screen
- `access.isRejectedRider` → rejected/reapply screen
- `access.isRider` → rider panel
- otherwise → customer shell (floating glass bottom nav with Home/Orders/Cart/Support/Profile tabs)

`AuthProvider` subscribes to `authStateChanges` exactly once in its constructor, then
subscribes to `RoleService.watchAccess(uid)` when signed in so approval, rejection,
disabling and reapply update the UI live. The customer shell separately syncs FCM
permission/tokens on startup and app resume.

### Why is `PricingService` pure Dart?

It is the single source of truth for line totals, subtotal, total weight, distinct lines,
distance/weight/item surcharges, delivery fee and final total. Cart, checkout bill and
saved order all call it, so displayed and stored totals cannot diverge. No Flutter or
Firebase imports make it fast and easy to unit-test.

### How is the C++ flow mapped to screens?

| Module | Flutter flow |
|---|---|
| Account | login/signup/recover/change/profile/logout + rider signup/status |
| Cart | store menu → search/menu → add dialog → cart → remove |
| Billing/Support | three-step checkout bill/payment + support screen (complaints/FAQ; no rating) |
| Shipment | map pin/current location/place search + address/distance → billing → pending order → My Orders live status |
| Notifications | FCM token registration + permission card + Cloud Function push on rider acceptance |
| Admin | products, rider applications, approved riders, orders, numbered complaints with detail page |
| Rider | available orders, atomic claim, deliver, return with reason, history |

### Why named routes?

`AppRoutes.onGenerateRoute` centralizes pushed routes; `AuthGate` is the home route.
Named routes keep checkout/order-success navigation explicit and screens independent of
constructor wiring.

## Security and authentication questions

### How does the three-attempt cooldown work?

`AuthProvider` counts failed sign-ins. On the third failure it starts a 30-second
cooldown with a periodic timer and rejects further login calls until it expires. Login
is disabled and shows remaining seconds. Success or expiry resets the counter. Durations
are constructor-injectable so tests use milliseconds.

### Why is the cooldown client-side?

It is UX, not a security boundary. Restarting the app clears local state; Firebase also
applies server-side throttling. Production would enforce per-account/IP limits on a
trusted backend.

### How does password recovery avoid email enumeration?

The app validates email format, calls Firebase, and always shows: “If an account exists
for this email, a reset link has been sent.” `user-not-found` (when enumeration
protection is off) is treated as success. Existing passwords are never read or shown.

### How does change password work?

Enter old password and new password twice → `FirebaseAuthService` builds an
`EmailAuthProvider.credential` → `reauthenticateWithCredential` → `updatePassword`.
Wrong old password and `requires-recent-login` map to friendly messages. New password
uses the same ≥6 chars / digit / special-character rule.

### What happens if the profile write fails during signup?

Auth user is created first, then `users/{uid}` (and for riders, `riderRequests/{uid}`)
is written. If the Firestore write fails, the service deletes the newly created Auth
user; if rollback delete also fails, it signs the user out. Known caveat: rollback
depends on network/auth state.

### How is admin access controlled?

Admin is predefined only. Create the Auth user in the Firebase Console, then create
`roles/{uid}` with `role: "admin"`, `active: true`. Normal signup and rider signup never
write `roles`. Rules make `roles/{uid}` readable by the owner/admin and writable **only
by an admin**, so no client can self-promote.

### How does rider signup and approval work?

Rider signup writes `users/{uid}` and `riderRequests/{uid}` with `status: "pending"` and
required fields, and no `roles/{uid}`. `AuthProvider` sees a pending application and
shows the pending screen. Admin approval writes `roles/{uid}`
(`role: "rider"`, `active: true`) and updates the request to `approved` in a batch; the
live `watchAccess` stream switches the rider to the rider panel without logout. A
rejected rider can edit and reapply; rules allow only `rejected → pending` owner
updates. Approved riders cannot edit CNIC/license/vehicle and rules deny those updates.

### How are disabled riders handled?

`RoleService.setRiderActive` updates both `roles/{uid}.active` and
`riderRequests/{uid}.active` in a batch. `resolveAccess`/`watchAccess` reports
`isDisabled` when a role or approved request has `active == false`, and `AuthGate` shows
the disabled screen live. Rules also require `active == true` in `isAdmin()`/`isRider()`,
so disabled accounts cannot perform role actions.

### What do Firestore rules enforce?

- `users/{uid}`: owner or admin read; owner create/update; admin update; delete denied.
- `users/{uid}/devices/{token}`: owner-only read/create/update/delete (FCM tokens).
- `roles/{uid}`: owner or admin read; admin-only writes; owner cannot self-promote.
- `riderRequests/{uid}`: owner/admin read; owner create as `pending` with required string
  fields; owner update only `rejected → pending`; admin approve/reject/disable/delete.
- `products/{id}`: signed-in read of active products; admin reads all; admin-only writes.
- `orders/{id}`: signed-in owner create as `pending` with `riderId == null` and numeric/
  list fields; read by owner, admin, or rider when order is pending or assigned to that
  rider; update by admin, or rider only for claim/return/deliver transitions with only
  the allowed changed keys; delete denied. Returned orders are not filtered by
  `blockedRiderIds`; the field is legacy/ignored.
- `complaints/{id}`: signed-in owner create with text 1–100 chars and `resolved == false`;
  admin read/update; delete denied.
- Everything else denied.

### Can rules prevent a malicious client from sending a wrong total?

No. Rules verify ownership, roles, statuses, allowed transitions and field shapes, but
cannot recompute the delivery-fee arithmetic. Totals are client-side by design. The one
Cloud Function only sends FCM notifications and does not validate pricing. A production
system would recompute the bill in a trusted backend. This is a documented limitation.

### Is hidden weight truly secret?

No. `weightKg` is hidden from customer UI and the surcharge breakdown is not shown, but
authenticated clients can read product documents containing `weightKg`. True secrecy
would need server-side separation. It is a UI/requirement distinction, not encryption.

## Pricing and ORS questions

### What is the delivery fee formula?

```
distanceFee     = 100 (<=5 km) | 200 (<=10 km) | 300 (>10 km)
weightSurcharge = 0 (<=5 kg) | 50 (<=10 kg) | 100 (>10 kg)
itemSurcharge   = 0 (<=2 lines) | 25 (<=5 lines) | 50 (>5 lines)
deliveryFee     = distanceFee + weightSurcharge + itemSurcharge
total           = round2(subtotal + deliveryFee)
```

- Distance is ORS **driving** road distance from fixed store `33.713806, 73.024694`.
- Weight = Σ(`product.weightKg` × quantity); `weightKg` is per-unit hidden shipping
  weight, admin-editable.
- Distinct lines = number of cart lines after duplicate merge (not total quantity).
- Customer sees only the final delivery fee, not the breakdown or weights.
- Loyalty points and discounts remain removed; flat Rs. 500 is superseded.

### Why `flutter_map` + ORS?

`flutter_map` displays OpenStreetMap tiles and lets the customer tap a pin without
needing a paid Google Maps key. ORS provides three free-tier REST calls:
`/pelias/v1/search` (place suggestions), `/pelias/v1/reverse` (pin → editable address
label) and `/openrouteservice/v2/directions/driving-car` (store → pin road
distance/duration) on `api.heigit.org` (the old `api.openrouteservice.org` host was shut
down in late 2026). `OrsRouteService` parses GeoJSON
`features[0].properties.summary.distance` (meters → km) and `features[0].properties.label`.
Without a key, `OsmRouteService` uses Nominatim search/reverse geocoding and OSRM demo
routing. `GeolocatorLocationService` supplies **Use current location** with permission
and location-service checks; the app requests location permission only on demand.

### How does the map picker work?

The customer can tap the map, search for a place (debounced, min 3 chars), or use
current GPS location. Search/current location only move the pin; the selected location
is committed when the customer taps **Use this location**, which then calls reverse
geocode + driving directions. This prevents a search tap or GPS jump from silently
changing the delivery fee. The route/distance result is returned to checkout only on
success.

### What happens when routing fails?

`MapPickerScreen` calls `resolveDestination` when the user confirms the pin. When
`ORS_API_KEY` is present, `OrsRouteService` handles routing. Without a key,
`OsmRouteService` automatically uses the keyless OpenStreetMap fallback: OSRM
demo for road distance and Nominatim for reverse geocoding (falling back to a
coordinate label if the address lookup fails). Any timeout, network error,
non-200 status or malformed response throws `RouteFailure`, shows a friendly
message with **Retry**, and does not return a location. Checkout stays blocked
and no fee is guessed.

### Where is the ORS key stored?

Optional; when supplied it is not in source or Git. It is read from
`String.fromEnvironment('ORS_API_KEY')` via `AppConfig` and passed at run time:

```powershell
flutter run -d <device-id> --dart-define=ORS_API_KEY=<key>
```

It is embedded in the client binary; rotate after the demo and restrict it in the ORS
dashboard.

### Why keep distance in the order if fee depends on it?

`distanceKm` is saved as the shipment record and is the input to the distance fee tier.
Old v1 `distanceKm` was only shipment info because the fee was flat; that is superseded.

### How do rider-accepted push notifications work?

The customer shell registers the device FCM token at `users/{uid}/devices/{token}` and
requests Android 13+/iOS notification permission once if not determined. A Firestore
trigger Cloud Function (`functions/index.js`, `notifyCustomerOnOrderAssigned`, Node 22)
fires when `orders/{orderId}` becomes `status: "assigned"` with a rider; it reads the
customer's device tokens and sends an FCM multicast titled “Rider accepted your order”
with rider name/tracking ID. Invalid tokens are deleted. Foreground messages are shown
via `flutter_local_notifications` on channel `grocery_orders`; background/tray messages
are shown by FCM using the same channel. Tokens are unregistered before logout and when
permission is denied. The function requires Blaze billing to deploy; client-side
registration/permission handling works independently.

## Order, rider and admin questions

### Why are order statuses `pending/assigned/delivered/cancelled` instead of `locked`?

The three-role workflow needs a rider lifecycle. New orders start `pending`. A rider
claims → `assigned`; delivers → `delivered`; admin can cancel → `cancelled` (or
unassign → `pending`). Old v1 orders may still have `status: "locked"`; they are not
migrated and do not enter the rider pending pool.

### How does atomic claiming work?

`FirestoreOrderService.claimOrder` runs a Firestore transaction: it reads the order and
checks `status == pending` and `riderId == null`, then updates `status: assigned`,
`riderId`, `riderName`, `assignedAt`, `updatedAt`. Firestore serializes conflicting
transactions, so only the first rider succeeds; the second gets a friendly `OrderFailure`.
Rules repeat the same checks, including `resource.data.status == 'pending'`,
`resource.data.riderId == null`, plus `changedOnly(...)`. There is no blocked-rider
filter anymore; `blockedRiderIds` is legacy and ignored.

### How does unable-to-deliver / return work?

Rider must enter a reason (≥3 trimmed chars). `returnOrder` transaction checks the
caller is the assigned rider and status `assigned`, then sets `status: pending`,
`riderId: null`, `riderName: null`, `assignedAt: null`, appends a
`deliveryAttempts` entry `{riderId, riderName, reason, at}`, and updates `updatedAt`.
The order immediately appears in **Available** for the same rider and every other rider.
The legacy `blockedRiderIds` field may still be allowed by rules on old documents, but
the app no longer writes/checks it. Rules allow only those changed keys on return.

### How does delivering work?

`markDelivered` transaction checks caller is assigned rider and status `assigned`, then
sets `status: delivered`, `deliveredAt`, `updatedAt`. Rules allow only `status`,
`deliveredAt`, `updatedAt` changes. Delivered and cancelled orders are closed; admin
cannot cancel delivered, and rider cannot return after delivery.

### How do admin assign/reassign/unassign/cancel work?

`adminAssignOrder` transaction allows pending/assigned orders and writes `assigned`,
`riderId`, `riderName`, `assignedAt` (overwrites previous rider on reassign).
`adminUnassignOrder` returns assigned → pending and clears rider fields.
`adminCancelOrder` allows pending/assigned → cancelled and clears rider fields.
Admin UI lists only approved riders with `active == true`; the rider stream is cached in
the sheet state so selecting a dropdown value does not resubscribe/reset. Rules allow
admin updates on orders without field restrictions.

### Why `FieldValue.serverTimestamp()`?

Device clocks can be wrong. Server timestamps record when Firestore accepted the order,
assignment, attempt or delivery. `Order.toMap()` omits `createdAt`; services add server
timestamps for lifecycle events. `DeliveryAttempt.at` is a local `DateTime` snapshot
inside an array element.

### Why `add()` instead of a client-generated order ID?

`add()` creates one auto-ID document per order and avoids client ID collisions. The
visible tracking ID (`TRK` + 4 random digits) is separate and not the document ID.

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

Only the first route (`AuthGate`) survives; store/cart/checkout routes are removed.
Back from success goes to the account menu, not checkout.

### When is the cart cleared?

`CheckoutProvider.placeOrder` returns a non-null `Order` only after
`OrderService.placeOrder` completes. Then checkout clears the cart and navigates to
success. On failure/timeout, cart and form remain for retry.

### What happens on timeout/failure?

The order write has a 15-second timeout and maps timeout/Firestore failures to a
friendly `OrderFailure`; the screen shows a SnackBar with Retry and disables the button
while placing. Known limitation: if the server commits after timeout, retry can create a
duplicate; production would use idempotency keys.

### Why is there no default payment method?

The requirement says the user must choose. `CheckoutProvider.paymentMethod` starts
`null`; chips are unselected; placing without selection shows “Please choose a payment
method.”

### Are card details stored?

No. Card number, PIN and CVV exist only in `TextEditingController`s in
`CheckoutScreen`, are obscured, digits-only, validated 16/4/3 digits and discarded. The
`Order` model stores only `paymentMethod` (`cod`/`card`). No logs include card data, and
the order-service test asserts no card/PIN/CVV keys reach Firestore.

### How does the customer see rider info?

`OrderDetailsView` shows the assigned rider's `riderName` when present. Rider phone is
never stored on the order, never fetched into customer UI, and never shown. Customer
sees only statuses Pending/Assigned/Delivered/Cancelled.

### Why can a customer only see the final delivery fee?

The requirement says customers see only the final delivery fee; hidden weights are
admin-editable. Checkout helper text and Support FAQ were adjusted not to expose the
weight/item surcharge breakdown. The bill shows subtotal, final delivery fee and total.

## Cart and catalog questions

### How does duplicate handling work?

`CartProvider.addItem` finds a line by product (id when available, else name). If it
exists, the UI asks “Already in cart … Add more?”; if confirmed, a quantity dialog
merges the new quantity into the existing line. `CartProvider` returns false if merged
quantity would exceed 100, leaving the cart unchanged.

### How does search work?

The query is trimmed/lowercased and compared against product name **and category**
contains. The catalog is the live Firestore active-product stream. Empty query shows a
prompt; no match shows “Item not found”.

### Why quantity limited to 2 decimals and 100?

Requirements: positive decimal quantities with at most two decimals and max 100 per
line. Validators check format then range; `CartProvider` enforces the same cap on merge.

### Why no loyalty points or discount?

Removed by revised requirements. Cart/provider/UI have no loyalty state;
`PricingService`/`Order` have no discount field. FAQ matches. See
`docs/REQUIREMENTS_CHANGELOG.md`.

### Why no stock counts?

Out of scope by requirement. Admin hides unavailable products with `active: false`
(soft delete); customer queries only read active products. Products are never deleted
from the catalog UI.

### What happens if the cart is empty at Checkout?

Store menu checks `CartProvider.isEmpty` and shows a SnackBar instead of opening
checkout. The bill step also handles empty cart defensively; `CheckoutProvider` rejects
empty items before writing.

### Why does the catalog start only after login?

Firestore rules require authentication to read products. `CatalogProvider` is a proxy
that subscribes when `AuthProvider.user?.uid` becomes non-null and cancels on logout, so
customers never hit permission-denied before sign-in.

## Firestore data model recall

```text
users/{uid}
  name, email, username, phone(11 digits), createdAt(server), updatedAt(server)

users/{uid}/devices/{token}         // FCM token doc id, owner-only
  token, platform, updatedAt(server)

roles/{uid}                        // admin-only writes
  role("admin"|"rider"), active(bool), updatedAt(server)

riderRequests/{uid}
  name, email, phone, cnic, licenseNumber, vehicleNumber,
  status("pending"|"approved"|"rejected"), active(bool),
  reviewedBy(adminUid|null), reviewedAt(server|null),
  createdAt(server), updatedAt(server)

products/{id}
  name, price, unit, category, weightKg(hidden), active(bool),
  createdAt(server), updatedAt(server)

orders/{autoId}
  uid,
  items[{name, qty, unit, unitPrice, lineTotal, productId, weightKg}],
  subtotal, deliveryFee, total,
  paymentMethod("cod"|"card"),
  deliveryAddress, billingAddress, distanceKm,
  trackingId("TRK"+4 digits),
  customerName, customerPhone, deliveryLat, deliveryLng,
  totalWeightKg, lineCount,
  status("pending"|"assigned"|"delivered"|"cancelled"),
  riderId|null, riderName|null,
  deliveryAttempts[{riderId, riderName, reason, at}],
  blockedRiderIds[uid],            // legacy only; ignored
  assignedAt|null, deliveredAt|null, cancelledAt|null,
  createdAt(server), updatedAt(server)

complaints/{autoId}
  uid, text(1..100), resolved(bool), resolvedAt(server|null),
  createdAt(server)
```

No discount, loyalty, stock, card/PIN/CVV or rider phone fields.
`blockedRiderIds` is retained for old orders but no longer blocks acceptance.

## Tricky examiner questions

**“Can a user read another user's order?”** No — rules allow owner, admin, or a rider
only when the order is pending or assigned to that rider.

**“Can a customer edit a saved order?”** No — customer updates are denied; only admin or
the assigned rider's claim/return/deliver transitions are allowed.

**“Can a rider claim an order already assigned, or reaccept after returning it?”** A
rider cannot claim an assigned order (`status` must be `pending`, `riderId == null`).
After a return the order is `pending` again, so **any rider — including the rider who
returned it — can accept it**; `blockedRiderIds` is legacy and ignored, while
`deliveryAttempts` still logs the return reason.

**“How are admin complaints numbered and resolved?”** The admin list numbers the
currently displayed/filtered complaints `#1`, `#2`, … (numbering re-runs when the
unresolved-only filter changes). Tapping a card pushes `AdminComplaintDetailScreen` with
message/customer UID/timestamps; **Mark resolved** calls `ComplaintService.markResolved`
there, not inline.

**“What changed in customer Support and phone validation?”** The Support “Rate your
experience” section was removed entirely (complaints + FAQ remain). Phone inputs accept
digits only, cap at 11, and validators require exactly 11 digits in checkout, profile
edit and rider signup/reapply.

**“How does the floating customer nav animate?”** `CustomerShell` uses a glass pill
(`BackdropFilter` + translucent border) and an `AnimationController` that interpolates
the knob's horizontal position while temporarily scaling it wider/shorter (squash and
stretch) mid-slide. The five main tabs live in a `PageView`: swiping left/right updates
the selected index through `onPageChanged` so the knob follows, and tapping a tab calls
`animateToPage`; Shop stays a separate overlay. `customerNavInset` uses the larger of
`padding`/`viewPadding` (Scaffold strips body bottom padding), keeping the Cart
totals/Proceed panel, Shop cart bar and scroll content clear of the floating pill; the
knob hides on the Shop page.

**“Can a rider edit CNIC/license/vehicle after approval?”** No — no UI edit path and
rules allow owner update only from `rejected` to `pending`; approved riders cannot write
their request.

**“Can a user make themselves admin?”** No — `roles/{uid}` is admin-write-only and
signup never creates a role document. First admin is manual in the Console.

**“Can a malicious client send a wrong total or fake role?”** Role claims are denied by
rules; wrong totals are possible in principle because rules do not recompute fee
arithmetic (client-side by design). Documented limitation; production needs a trusted
backend.

**“Why not store the cart in Firestore?”** In-memory cart is in scope; cleared on logout.
Storing would add sync/conflict handling.

**“Why is the ORS key not in the repo?”** Secret hygiene; passed via `--dart-define`,
not committed, rotate after demo. It is still embedded in the client binary, which is
acceptable for a course demo.

**“What if ORS is down?”** With an ORS key configured, pin confirmation/search fails
with Retry and checkout remains blocked (no silent guessed fee). Without a key, the app
uses keyless OSRM/Nominatim fallback and still shows Retry on failure.

**“Why do old orders say locked?”** v1 schema; not migrated. New orders use the
four-status lifecycle. Old orders remain readable by owner/admin but are not in the rider
pool.

**“What happens when a rider is disabled while assigned an order?”** Disabled rider
cannot perform role actions (rules require active role); admin can reassign/unassign the
order. The rider's app shows the disabled screen live.

**“Why so many tests?”** Critical logic is testable without a device: pricing tiers,
validators (including exactly-11-digit phone), catalog, cart, auth cooldown/logout
cleanup, checkout order shape, rider/admin order lifecycle (including returned order
availability), role approval/reapply/disable, route + place search, complaint numbering
and detail resolution, login validation and a widget checkout flow. All use fakes and
run fast (93 tests, analyzer clean), including swipe/nav sync, edge rubberband bounce,
Home mask and Profile follow-through replay, the one-shot order-success pulse and the
billing scroll/blink guidance.

**“What was the hardest part?”** Keeping client totals, Firestore security rules and
transactional order transitions consistent across three roles, plus making live role
access and checkout state reset cleanly without notifiers importing Firebase.

**“What would you add with more time?”** Server-side repricing, idempotent order IDs,
persisted cart/offline support, real payment gateway, product/rider photos, admin
account-management UI, true hidden-weight separation, and device/APK CI.

## Commands to remember

```powershell
flutter pub get
flutter analyze
flutter test

# Run on a phone/emulator with ORS routing enabled
flutter run -d <device-id> --dart-define=ORS_API_KEY=<key>

# Build the release arm64 APK
flutter build apk --release --target-platform android-arm64

# Deploy current Firestore rules (rules already deployed 2026-12-17)
npx --yes firebase-tools login
npx --yes firebase-tools deploy --only firestore:rules --project onlicerystore-7862c

# Deploy FCM order-accepted Cloud Function (requires Blaze plan)
cd functions; npm install; cd ..
firebase deploy --only functions --project onlicerystore-7862c
```

## Last-minute checklist

- [ ] Firebase Email/Password provider enabled.
- [ ] `firestore.rules` deployed (compiled successfully on 2026-12-17 for
      `onlicerystore-7862c`).
- [ ] Blaze plan enabled; `notifyCustomerOnOrderAssigned` function deployed (or note
      push is awaiting Blaze upgrade; all other features work without it).
- [ ] Admin Auth user exists and `roles/{adminUid}` = `role: "admin"`, `active: true`.
- [ ] Catalog seeded by admin (20 products) or products added.
- [ ] `flutter analyze` clean; `flutter test` 93 passing.
- [ ] Phone/emulator online (release APK built at
      `build/app/outputs/flutter-apk/app-release.apk`); optionally run with
      `--dart-define=ORS_API_KEY=<key>`.
- [ ] Demo accounts ready: customer, admin, two riders (or sign up live).
- [ ] Firebase Console open to show `users` (+ `devices`), `roles`, `riderRequests`,
      `products`, `orders`, `complaints`, and Functions logs.
- [ ] Know pricing line: **distance tier (100/200/300) + weight (0/50/100) + items
      (0/25/50); customer sees final fee only**.
- [ ] Know order line: **auto-ID doc, `TRK####`, pending → assigned → delivered /
      cancelled, server time, cart cleared only after success, Back cannot return to
      checkout**.
- [ ] Know rider line: **atomic transaction claim, return requires reason + logs attempt
      and order becomes available to every rider including returner, deliver only
      assigned rider, admin reassign/unassign/cancel**.
- [ ] Know new UI lines: **11-digit phone everywhere, numbered complaints with detail
      page, Support rating removed, floating glass nav + squash/stretch knob + swipe-synced
      tabs, profile address row removed, billing-toggle scroll/double-blink guidance,
      map search/current location, FCM push on rider acceptance**.
