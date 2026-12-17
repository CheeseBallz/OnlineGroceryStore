# Requirements changelog

This file records requirement changes made after the initial project brief. Later stages
must follow the newest rules here, not the superseded ones.

## 2026-12-18 — Customer motion polish

| # | Module | Change | Supersedes |
|---|---|---|---|
| 1 | Customer tab edges | The customer `PageView` uses `BouncingScrollPhysics`. Overscrolling before Home or past Profile follows the drag with rubberband resistance, then springs back on release without changing the selected tab. | Clamped or unresponsive swipe feedback at the first and last tab edges. |
| 2 | Home reveal | Home plays a top-down feathered mask reveal on initial display and every return to Home, starting as it becomes active during a tap or swipe. Data refreshes while Home is active do not replay it. | Static Home appearance on tab visits. |
| 3 | Profile follow-through | Profile replays an 860 ms staged entrance on every visit: outer containers arrive first, then identity, contact, notification and account contents settle afterward with a small `easeOutBack` overshoot. Data refreshes while Profile is active do not replay it. | Single simultaneous fade-in for Profile content. |
| 4 | Order success | After the existing 460 ms check-badge pop-in, the badge pulses once and one soft ring expands and fades once; both are finite and removed at completion. | Static success badge after pop-in. |

All four respect `MediaQuery.disableAnimations` (reduced motion): Home and Profile jump to
their final state, and the order-success pop-in, badge pulse and ring are skipped. No new
packages were added.

Test status: **93 tests passed**, analyzer clean. New widget tests cover first/last-tab
rubberband bounce and spring-back, Home mask replay/data-refresh behavior, staged Profile
replay/no-refresh behavior, the one-shot order-success pulse and reduced-motion handling.
Release arm64 APK rebuilt at `build/app/outputs/flutter-apk/app-release.apk`.

---

## 2026-12-18 — Swipe navigation, Profile cleanup, checkout billing guidance and Cart placement

| # | Module | Change | Supersedes |
|---|---|---|---|
| 1 | Customer navigation | The five main customer tabs now live in a horizontal `PageView`. Swiping left/right changes pages and keeps the floating nav selection/knob in sync through `onPageChanged`; tapping a tab animates the same page view. Each tab keeps its state alive, and Shop remains a separate overlay with no page swipe. | Tab changes only through nav taps using an `IndexedStack`. |
| 2 | Profile | The delivery-address row and edit sheet are removed from Profile. Profile shows phone and email under **Contact details**; the delivery location is chosen from the checkout map picker, and continuing to the bill saves it to `users/{uid}.address` so Home's **Deliver to** label stays in sync. | Editable delivery address in Profile. |
| 3 | Checkout billing guidance | When the delivery address is valid, **Billing address is the same as delivery** is unchecked and the billing address is empty/invalid, tapping **Review bill** keeps the customer on step 1, smoothly scrolls to the checkbox and double-blinks/highlights it while the validation error remains visible. | Silent form validation failure with no guidance. |
| 4 | Cart/bottom clearance | `customerNavInset` now derives the real bottom safe area from the larger of `padding`/`viewPadding`. `Scaffold` strips body bottom padding when a bottom navigation bar exists, which previously left the Cart totals/Proceed panel and Shop cart bar too close to the floating pill. | Inset based only on `MediaQuery.padding.bottom`. |

Test status: **87 tests passed**, analyzer clean. New widget tests cover swipe/nav sync
and the checkout billing scroll/double-blink guidance. Release arm64 APK rebuilt at
`build/app/outputs/flutter-apk/app-release.apk`.

---

## 2026-12-17 — Rider return, numbered complaints, phone rule, glass nav, FCM push and map search

This entry refines the three-role expansion from the same day.

| # | Module | Change | Supersedes |
|---|---|---|---|
| 1 | Rider return | Returning an order with a required reason still sets it back to `pending`, clears rider fields and appends a `deliveryAttempts` entry, but **no longer blocks the rider**. Returned orders reappear in **Available** for every rider, including the rider who returned them. `blockedRiderIds` remains parseable/legacy on old orders only and is ignored by client logic and Firestore rules. | Earlier rule that added the rider to `blockedRiderIds` and excluded them from seeing/reaccepting that order. |
| 2 | Admin complaints | Complaints are displayed with index numbers `#1`, `#2`, … matching the currently displayed/filtered list order (unresolved-only or all). Each complaint card is tappable and opens a **separate full-screen detail page** with message, customer UID, timestamps, status and **Mark resolved**. Resolving happens on the detail page, not inline in the list. | Unnumbered list with inline resolve action. |
| 3 | Customer Support | The **“Rate your experience”** rating section (and its local thank-you state) is **removed entirely** from Support. Complaints and FAQ remain. | Local-only star rating UI on Support. |
| 4 | Validation | Phone must be **exactly 11 digits** after stripping non-digits. UI inputs use digits-only + max-11 formatters; applies to **checkout, profile edit, rider signup and rider reapply** flows. | Previous 10–15 digit phone rule. |
| 5 | Customer navigation | Customer shell uses a floating, glassmorphic bottom nav pill with a theme-gradient knob that slides between destinations with a horizontal stretch / vertical squash animation. Scrollable customer tabs reserve bottom clearance with `customerNavInset` so content and the Shop floating cart bar are not covered; knob is hidden on the Shop page. | Standard fixed/opaque bottom navigation bar. |
| 6 | Push notifications | When a rider accepts an order (`orders/{id}.status` becomes `assigned`), the customer receives an **FCM push** sent by Cloud Function `notifyCustomerOnOrderAssigned` (`functions/index.js`, Node 22). Customer devices register FCM tokens at `users/{uid}/devices/{token}`, tokens are removed before logout, foreground messages show via local notification channel `grocery_orders`, and Android 13+/iOS permission is requested once and surfaced in Profile (On / Turn on / Settings). Android manifest, notification icon and desugaring are configured. **Deployment requires Blaze billing**; rules are deployed, function code is ready, deploy command is blocked on Spark until upgraded. | No push/notifications; earlier project had no Cloud Functions and ran entirely on Spark. |
| 7 | Delivery map picker | The map picker adds **Use current location** (GPS via `geolocator`, permission/service handling and settings link) and a debounced **place search** field. Search uses ORS Pelias (`/pelias/v1/search`) when `ORS_API_KEY` is configured and keyless Nominatim otherwise. Pin tap, current location and search results move the pin; **Use this location** confirms and computes reverse-geocoded address + road distance. Road distance is computed only after confirmation. | Tap-only OpenStreetMap pin with no search/current-location option. |

### Scope and deployment notes for this entry

- No other new product features are added; the UI continues to use the existing theme
  and customer/admin/rider workflows.
- Cloud Function deployment: `firebase deploy --only firestore:rules` succeeded on
  `onlicerystore-7862c` (device-token rules included). `firebase deploy --only functions`
  failed because `onlicerystore-7862c` is on Spark and `cloudbuild.googleapis.com`
  requires Blaze. After upgrading at
  `https://console.firebase.google.com/project/onlicerystore-7862c/usage/details`, deploy
  `functions/` and verify push end-to-end on a physical device.
- Existing tests remain green; new tests cover returned-order availability, 11-digit phone,
  complaint numbering/detail/resolve, place search, logout cleanup ordering and base auth
  flows. At that stage: **85 tests passed**, analyzer clean.
- Release arm64 APK built successfully at
  `build/app/outputs/flutter-apk/app-release.apk`; on-device smoke test is pending until
  a phone is connected to ADB.

---

## 2026-12-17 — Three-role expansion, Firestore catalog, ORS and hidden-weight pricing

> **Superseded in part** by the rider-return, complaints/Support, phone, navigation, FCM
> push and map-search entry above (same day). Keep this section for historical context.

This entry supersedes the flat Rs. 500 delivery fee and the hardcoded 20-item catalog from
2026-12-16. Loyalty points and discounts remain removed.

| # | Module | Change | Supersedes |
|---|---|---|---|
| 1 | Roles | The app now has three roles in one Flutter app: **User/Customer**, **Admin** and **Rider**, routed by `AuthGate` from Firebase Auth + Firestore. Role documents live at `roles/{uid}` and **only admins write them**; access is watched live. | Single customer-only app with no role documents. |
| 2 | Admin | **Admin is predefined only, never via signup.** The first admin Auth user and `roles/{uid}` (`role: "admin"`, `active: true`) are created manually in the Firebase Console. Normal signup never creates an admin. | Customer-only signup; no admin concept. |
| 3 | Catalog | **Catalog moved from hardcoded Dart to Firestore `products/{id}`.** Product fields: `name`, `price`, `unit`, `category`, hidden `weightKg`, `active`. Admin can add/edit products, toggle active (soft delete), and seed the 20 starter products when empty. **No stock counts.** Customer queries read `active == true` only and require authentication. | Hardcoded 20-item `lib/data/catalog.dart` catalog and prices. |
| 4 | Pricing | **Flat Rs. 500 delivery fee removed.** Delivery fee is now ORS road distance + hidden weight surcharge + hidden distinct-line surcharge. Customer UI shows only the final delivery fee, not the breakdown or hidden weights. | 2026-12-16 flat `deliveryFee = 500.00` and distance only as shipment information. |
| 5 | Shipment / Map | Checkout now selects the delivery location with an **OpenStreetMap pin** (`flutter_map`). Confirming the pin calls **ORS reverse geocoding** to prefill an editable address and **ORS driving directions** from the fixed store location for road distance. If routing fails, checkout is **blocked** and offers **Retry**; no fee is guessed. Store location fixed at `33.713806, 73.024694` (33°42'49.7"N, 73°01'28.9"E). | Manual numeric distance entry; no map, reverse geocoding or route failure gate. |
| 6 | Account / Profile | Customer signup/login remains normal. **Phone can be added/edited later in Profile, but is required before checkout** and is saved to the profile when continuing to the bill. | No phone field requirement. |
| 7 | Orders | Orders now use lifecycle statuses **`pending`, `assigned`, `delivered`, `cancelled`** instead of `locked`. Customers have **My Orders** with live status and live detail. Assigned rider **name is visible** to the customer; rider phone is never stored or shown. | Order written once as `status: "locked"`, no customer order history. |
| 8 | Rider | **Rider self-signup from the login screen.** Fields: name, email, phone, password, CNIC, license number, vehicle number. **No rider photo.** Rider is pending until admin approval; rejected riders can edit and reapply; approved riders cannot edit CNIC/license/vehicle. | No rider role or application flow. |
| 9 | Rider panel | Riders see unassigned orders with full details. **First rider atomically claims** an order via a Firestore transaction. Rider can mark delivered or mark **unable to deliver** with a required reason; returning an order sets it back to `pending`, logs a delivery attempt and blocks that rider from reaccepting it. Rider sees assigned/delivered history. | No rider panel, claiming or delivery attempts. |
| 10 | Admin panel | Admin can manage products, view/approve/reject rider applications, view approved riders (enable/disable, send password-reset email), view all orders (assign/reassign approved active rider, unassign, cancel), and view/filter complaints and mark them resolved. | No admin panel or management tools. |
| 11 | Security rules | `firestore.rules` rewritten for all collections, role checks via `roles/{uid}`, admin-only role writes, authenticated active-product reads, rider claim/return/deliver transitions, blocked-rider checks, and complaints admin read/update. **No Cloud Functions or paid plan.** Rules verify ownership/roles/statuses/transitions but do not recompute fee arithmetic (totals remain client-side by design). | Customer-only rules with locked-order immutability and no roles/catalog/rider/admin access. |

### Updated pricing formula

```
subtotal = Σ(unitPrice × quantity)

distanceFee:
  road distance <= 5 km   -> Rs. 100
  road distance <= 10 km  -> Rs. 200
  road distance > 10 km   -> Rs. 300

weightSurcharge (total kg = Σ(product.weightKg × quantity)):
  total weight <= 5 kg    -> Rs. 0
  total weight <= 10 kg   -> Rs. 50
  total weight > 10 kg    -> Rs. 100

itemSurcharge (distinct cart lines after duplicate merge):
  lines <= 2              -> Rs. 0
  lines <= 5              -> Rs. 25
  lines > 5               -> Rs. 50

deliveryFee = distanceFee + weightSurcharge + itemSurcharge
total       = roundTo2Decimals(subtotal + deliveryFee)
```

`PricingService` remains the single pure-Dart source of truth for cart, bill summary and
the saved order.

### Scope boundaries recorded

- **COD + simulated card only.** Card number/PIN/CVV are validated and discarded, never
  stored or sent; only `paymentMethod` (`cod` or `card`) is saved. No payment gateway.
- **Product photos and rider photo are out of scope.**
- **Billing address keeps same-as-delivery option**; when unchecked, a separate billing
  address is required.
- **Hidden weight is admin-editable** per product (`weightKg`). It is hidden from customer
  UI only; authenticated clients can technically read product documents containing it.
- **Customer sees only the final delivery fee** on the bill/order screens; hidden weight
  and item-count breakdowns are not displayed to customers.
- **No stock counts** on products; hiding is via `active: false` (soft delete).
- **Old v1 orders are not migrated.** Existing orders with `status: "locked"` remain
  readable by their owner/admin but do not enter the rider pending pool.
- **ORS key is supplied at run time** via `--dart-define=ORS_API_KEY=<key>` and is not
  committed; it must be rotated after the demo.

### Assumptions recorded

- Roles are stored at `roles/{uid}` with `role` and `active`; rider applications and
  approval/disable state are stored at `riderRequests/{uid}`.
- `blockedRiderIds` plus `deliveryAttempts` on the order are used for the return/block
  flow, and both rules and the transactional claim check enforce that a blocked rider
  cannot reaccept the same order.
- Admin assignment only offers approved riders with `active == true`.
- Rider applications are sorted client-side; no composite Firestore indexes are required.
- Store coordinates are fixed in `lib/config/app_config.dart` and are not editable in the
  app.
- Checkout keeps the three-step flow: delivery details (phone, map/address, billing) →
  bill summary → payment.
- `flutter analyze` is clean and `flutter test` passes **66 tests** (including new pricing
  tiers, rider/admin order lifecycle, and role application/approval/reapply/disable
  tests). Rules compiled and were deployed to `onlicerystore-7862c` on 2026-12-17.
- Physical Android device testing is still required; the preparation workspace has no
  Android SDK/Java toolchain.

### Unchanged from 2026-12-16

- Loyalty points and discount remain removed entirely.
- Email/password Firebase Auth + Firestore backend.
- Checkout bill → payment → place order flow; cart cleared only after a successful write.
- `TRK####` visible tracking ID; order document uses an auto-ID; server timestamps.
- No payment method selected by default.
- Complaint text 1–100 characters; FAQ and local-only rating thank-you remain in Support.
- Generic password-recovery message and client-side login cooldown behavior.
- `PricingService` remains the single source of truth for money calculations.

---

## 2026-12-16 — Pricing and loyalty changes (historical; flat fee superseded on 2026-12-17)

> **Superseded note:** Item 3 below (flat Rs. 500 delivery fee) was replaced on 2026-12-17
> by ORS road distance + weight surcharge + item surcharge. Items 1–2 (loyalty and
> discount removal) still apply.

| # | Module | Change | Supersedes |
|---|---|---|---|
| 1 | Cart | **Loyalty points removed entirely.** No +5 per new line, no -5 on remove, no points display, no reset after an order. | Initial rule "loyalty points: display only; +5 per NEW cart line, -5 on removing a line; reset to 0 after a successful order." |
| 2 | Billing | **Discount removed entirely.** No 2.5% discount over Rs. 1000, no discount line in the bill summary, no discount field in the saved order. | Initial pricing pipeline discount rule and the FAQ note "discount is 2.5% above Rs.1000". |
| 3 | Shipment | **Distance-based delivery fee removed.** Every order had a **flat delivery fee of Rs. 500.00**, regardless of distance. *(Superseded 2026-12-17.)* | Initial fee rule: ≤5 km Rs.100, ≤10 km Rs.200, >10 km Rs.300. |

### Pricing formula at that time

```
subtotal    = Σ(unitPrice × quantity)          // double
deliveryFee = 500.00                            // flat, constant
total       = roundTo2Decimals(subtotal + deliveryFee)
```

### Assumptions recorded at that time

- Distance was collected in checkout and saved as `distanceKm` even though it did not
  affect the fee.
- The order document no longer contained a `discount` field.
- Loyalty point state was removed from `CartProvider`.
- Delivery fee was fixed, so `PricingService.deliveryFee` took no distance parameter.
- Orders were saved once as `status: "locked"`; this was replaced by lifecycle statuses
  on 2026-12-17.
