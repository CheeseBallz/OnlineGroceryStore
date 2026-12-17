# Firebase and ORS Setup Guide (setup / reconfigure)

This project uses **Firebase Authentication (email/password)**, **Cloud Firestore**,
**OpenRouteService (ORS)** for road distance/reverse geocoding, and
**OpenStreetMap** tiles in `flutter_map`.

The Flutter side is already wired in `pubspec.yaml`; this guide covers the Firebase
Console clicks, FlutterFire configuration, rules deployment, manual admin bootstrap and
the ORS API key.

> This workspace was prepared on Flutter 3.47.7 / Dart 3.13.5. Firebase packages resolved to
> `firebase_core 5.3.0`, `firebase_auth 7.2.0`, `cloud_firestore 7.3.0`, `provider 6.1.6`;
> map/routing packages are `flutter_map 8.4.0`, `latlong2 0.10.1`, `http 1.7.0`.
>
> **This workspace is already connected** to Firebase project `onlicerystore-7862c`:
> `lib/firebase_options.dart` and `android/app/google-services.json` exist, the Google
> Services Gradle plugin is applied, and `.firebaserc` selects the project. The current
> `firestore.rules` were **deployed successfully to `onlicerystore-7862c` on 2026-12-17**
> with `npx firebase-tools deploy --only firestore:rules`. You only need to re-run
> `flutterfire configure` if you move to a different Firebase project or machine.
>
> Before the demo, make sure **Email/Password** is enabled, the admin role document exists
> (section 7), and you run with `--dart-define=ORS_API_KEY=<key>` (section 8).

---

## 0. Prerequisites

- Flutter SDK working: `flutter doctor` shows **Android toolchain ✓** and a device/emulator.
- Android Studio installed (for the Android SDK + emulator). If `flutter doctor` reports
  "Unable to locate Android SDK", open Android Studio once, install the SDK via
  **Settings > Languages & Frameworks > Android SDK**, then run `flutter doctor --android-licenses`.
- A physical Android phone or emulator for the demo (the workspace used to prepare this
  code did not have the Android SDK/Java toolchain installed).
- A Google account for the Firebase Console.
- **Windows only:** enable Developer Mode (Settings > System > For developers, or run
  `start ms-settings:developers` and switch it on). Flutter needs symlink support to build
  projects that contain plugins; `flutter pub add` may print
  "Building with plugins requires symlink support" until this is enabled.
- Node.js 20+ (for `npx firebase-tools`) — the Firebase CLI can be run without a global
  install using `npx --yes firebase-tools ...`.
- An **OpenRouteService API key** from <https://openrouteservice.org/dev/#/signup>
  (free tier is enough for the demo).

---

## 1. Create the Firebase project

Skip this if you are using the existing `onlicerystore-7862c` project.

1. Open <https://console.firebase.google.com> and click **Create a project** (or "Add project").
2. Project name: `online-grocery-store` (any name works). Note the **project ID** Firebase
   generates for you.
3. Google Analytics is **not** needed; you can disable it.
4. Wait for provisioning, then click **Continue**.

---

## 2. Enable Email/Password sign-in

1. Left menu: **Build > Authentication**. If prompted, click **Get started**.
2. Open the **Sign-in method** tab.
3. Click **Email/Password**.
4. Turn **Enable** ON for the first toggle ("Email/Password"). Leave "Email link
   (passwordless sign-in)" OFF.
5. **Save**.

No other provider (Google, Phone, Anonymous) is needed. Because login is email + password
only, no SHA-1 fingerprint is required.

---

## 3. Create Cloud Firestore

1. Left menu: **Build > Firestore Database** > **Create database**.
2. **Location:** pick the region closest to you (it cannot be changed later). For example
   `asia-south1` (Mumbai) or `asia-southeast1` (Singapore).
3. **Security rules:** choose **Start in production mode** (all client access denied until
   we deploy our own rules in section 6).
4. Click **Create**.

You do **not** need to create collections by hand. The app creates documents in:

- `users/{uid}` — customer/rider profile
- `roles/{uid}` — admin/rider role; **only admins write this**
- `riderRequests/{uid}` — rider application + approval/disable state
- `products/{id}` — Firestore catalog (admin seeds/creates)
- `orders/{id}` — customer order + rider lifecycle
- `complaints/{id}` — support complaints

The only document you must create manually is the first `roles/{adminUid}` in section 7.
No composite indexes are required: queries avoid composite sorts and sort client-side
after streaming.

---

## 4. Register the Android app

You can do this in the console, or let `flutterfire configure` (section 5) create it for
you. If you do it manually:

1. Project overview (gear icon) > **Project settings** > **Your apps** > Android icon.
2. **Android package name:** `com.example.onlinegrocerystore`
   (must match `applicationId` in `android/app/build.gradle.kts`).
3. App nickname: `Online Grocery Store` (optional). **Debug signing certificate SHA-1:**
   leave empty (only needed for Google/phone sign-in).
4. Click **Register app**. You can skip downloading `google-services.json` and skip the SDK
   instructions — `flutterfire configure` handles the file/Gradle wiring.

---

## 5. Install the CLIs and run `flutterfire configure`

Only needed for a new project or machine. Run these in a terminal (PowerShell or cmd):

```powershell
npm install -g firebase-tools
firebase login
flutter pub global activate flutterfire_cli
```

> If PowerShell cannot find `flutterfire`, add `%LOCALAPPDATA%\Pub\Cache\bin` to your PATH
> and reopen the terminal. If `dart` on your PATH belongs to a different Dart SDK than
> Flutter's, prefer `flutter pub global activate flutterfire_cli` and make sure
> `C:\src\flutter\bin` comes first in PATH.

Now, from the project root (the folder containing `pubspec.yaml`):

```powershell
flutterfire configure
```

Answer the prompts:

1. **Select a Firebase project:** pick your project.
2. **Select platforms:** select **android** only (space toggles, Enter confirms).
3. **Android app:** if you registered the app in section 4, the CLI reuses it. Otherwise
   let it create a new Android app; accept the detected package name
   `com.example.onlinegrocerystore`.
4. Accept the default output file `lib/firebase_options.dart`.

Expected results after the command finishes:

- `lib/firebase_options.dart` exists and contains `DefaultFirebaseOptions.currentPlatform`.
- `android/app/google-services.json` exists.
- The Google Services Gradle plugin has been applied (recent FlutterFire CLI versions edit
  the Gradle files for you — accept any prompt to apply Gradle changes).

### If Gradle files were not updated (manual fallback)

This project uses Kotlin DSL Gradle files. Check/add:

- `android/settings.gradle.kts`, inside the existing `plugins { ... }` block:

  ```kotlin
  id("com.google.gms.google-services") version "4.4.4" apply false
  ```

- `android/app/build.gradle.kts`, inside the existing `plugins { ... }` block:

  ```kotlin
  id("com.google.gms.google-services")
  ```

`4.4.4` is a known-good Google Services plugin version; if Android Studio flags it as
outdated you may use a newer one from the
[Google Services plugin release notes](https://developers.google.com/android/guides/google-services-plugin).

> **Note about `firebase_options.dart`:** `lib/main.dart` imports this file and calls
> `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`. Running
> `flutterfire configure` overwrites it with your real project values. If you use a
> different Firebase project, re-run the command and replace
> `android/app/google-services.json` too.

Re-run `flutterfire configure` whenever you add another Firebase product or platform. It
is safe to run again and overwrites `lib/firebase_options.dart` with the same project's
values.

---

## 6. Deploy the Firestore security rules

The repository already contains:

- `firestore.rules` — multi-role rules (profiles, roles, rider applications, products,
  order lifecycle, complaints, deny everything else).
- `firebase.json` — tells the Firebase CLI where the rules file is.
- `.firebaserc` — default project `onlicerystore-7862c`.

The current rules are already deployed to `onlicerystore-7862c`. After any edit, redeploy
them.

### Option A — Firebase CLI (recommended)

```powershell
# Uses .firebaserc; this workspace has npx firebase-tools available and logged in.
npx --yes firebase-tools deploy --only firestore:rules --project onlicerystore-7862c
```

Expected output includes:

```text
cloud.firestore: rules file firestore.rules compiled successfully
firestore: released rules firestore.rules to cloud.firestore
+ Deploy complete!
```

If you are deploying to a different project, replace the project ID or run
`npx firebase-tools use --add` first. Do **not** run `firebase init firestore` unless you
want to recreate files; if you do, keep the existing `firestore.rules` when prompted.

### Option B — Firebase Console

1. **Firestore Database > Rules** tab.
2. Replace the whole editor content with the content of `firestore.rules`.
3. Click **Publish** and wait for "Rules published".

### Rules summary (what they enforce)

| Path | Create | Read | Update | Delete |
|---|---|---|---|---|
| `users/{uid}` | owner only | owner or admin | owner or admin | never |
| `roles/{uid}` | admin only | owner or admin | admin only | admin only |
| `riderRequests/{uid}` | owner only, `status == 'pending'` + required string fields | owner or admin | admin, or owner only when `rejected → pending` | admin only |
| `products/{id}` | admin only | signed-in and `active == true`, or admin (all) | admin only | admin only |
| `orders/{id}` | signed-in owner, `status == 'pending'`, `riderId == null`, valid numeric/list fields | owner, admin, or rider when `pending` or `riderId == caller` | admin, or assigned rider claim/return/deliver transitions only | never |
| `complaints/{id}` | signed-in owner, `uid == caller`, text 1..100 chars, `resolved == false` | admin only | admin only | never |
| anything else | never | never | never | never |

"Owner only" always means `request.auth != null && request.auth.uid == <uid>`; there are
no blanket `request.auth != null` writes. Role checks read `roles/{uid}` and require
`role` + `active == true`.

Rider order transitions allowed by rules:

- **Claim:** `pending` with `riderId == null` → `assigned` with `riderId == caller`; caller
  must not be in `blockedRiderIds`; only fields `status`, `riderId`, `riderName`,
  `assignedAt`, `updatedAt` may change.
- **Return:** `assigned` to caller → `pending`, `riderId == null`; only fields `status`,
  `riderId`, `riderName`, `assignedAt`, `deliveryAttempts`, `blockedRiderIds`, `updatedAt`
  may change.
- **Deliver:** `assigned` to caller → `delivered`; only fields `status`, `deliveredAt`,
  `updatedAt` may change.

### Quick rules check in the Console

Firestore Database > **Rules** > **Rules Playground**:

- `get` `orders/test` as an unauthenticated user → **Denied**.
- `get` `users/someone-else` authenticated as your uid → **Denied**.
- `get` `products/test` unauthenticated → **Denied**; authenticated with `active: true` →
  **Allowed**; authenticated with `active: false` → **Denied** unless admin.
- `create` `complaints/c1` authenticated, `uid` = your uid, `text` = 101 chars → **Denied**.
- `create` `orders/o1` authenticated with `status: "assigned"` or `riderId` set → **Denied**.
- `update` `orders/anything` as a non-admin/non-rider → **Denied**.
- `write` `roles/anyone` as a non-admin → **Denied**; as an admin → **Allowed**.
- `update` `riderRequests/uid` as the owner when existing status is `approved` → **Denied**.

---

## 7. Admin bootstrap (required once)

Admin is intentionally **predefined only**; normal signup and rider signup never create an
admin role, and the app has no admin signup screen.

1. Firebase Console → **Authentication → Users → Add user**.
2. Enter the admin email and a strong password; click **Add user**.
3. Copy the new user's **UID** (User UID column).
4. Firebase Console → **Firestore Database** → **Start collection**:
   - Collection ID: `roles`
   - Document ID: paste the admin UID
   - Fields:
     - `role` (string): `admin`
     - `active` (boolean): `true`
5. Save. The admin signs in through the normal login screen; `AuthGate` reads
   `roles/{uid}` and shows the admin panel. If the admin is already signed in when the
   document is created, the live snapshot switches to the admin panel without a restart.

If `roles/{adminUid}` is missing or `active` is not `true`, that account is treated as a
normal customer. The app never grants admin from signup.

### Seed the catalog

1. Sign in as admin → **Products**.
2. If the catalog is empty, tap **Seed starter catalog** to write the 20 products from
   `lib/data/catalog.dart` to Firestore `products`.
3. Edit `name`, `price`, `unit`, `category`, hidden `weightKg` or toggle active to hide a
   product (soft delete). There are no stock counts.
4. Products are readable only by signed-in users, so the customer catalog stream starts
   after login.

---

## 8. ORS API key and map routing

Map routing uses OpenRouteService:

- Reverse geocoding: `GET https://api.heigit.org/pelias/v1/reverse`
- Driving route: `GET https://api.heigit.org/openrouteservice/v2/directions/driving-car`

> The old `api.openrouteservice.org` host was shut down in late 2026. The app
> uses the current `api.heigit.org` paths (`/pelias/v1/reverse` and
> `/openrouteservice/v2/directions/driving-car`).

The fixed store coordinates are in `lib/config/app_config.dart`:

```text
Store latitude  = 33.713806
Store longitude = 73.024694
(33°42'49.7"N, 73°01'28.9"E)
```

The key is **not stored in source or committed**. Pass it at build/run time:

```powershell
flutter run -d <device-id> --dart-define=ORS_API_KEY=<your-ors-key>
```

Android Studio: add `--dart-define=ORS_API_KEY=<your-ors-key>` to the run configuration's
**Additional run args**. Release builds need the same define at build time.

Behavior when the key or network is missing:

- The OpenStreetMap pin picker still opens (tiles use the Internet).
- Tapping **Use this location** calls reverse geocode first, then directions.
- Any failure shows a friendly message plus **Retry**; the pin picker does not return a
  location, so checkout remains blocked and no fee is guessed.
- After a successful confirmation, the reverse-geocoded address prefills the editable
  delivery address and the ORS driving distance is used for the distance fee tier.

Security notes:

- `--dart-define` embeds the key in the client binary. Rotate the key after the demo and
  restrict it in the ORS dashboard.
- Never commit the key in source, docs, screenshots or Git history.
- OpenStreetMap's public tile server is used for the demo; follow its usage policy or use
  a commercial tile provider for production.

---

## 9. Pre-flight checklist before running the app

- [ ] Authentication > Sign-in method shows **Email/Password: Enabled**.
- [ ] Firestore Database exists and the current `firestore.rules` are published (deployed
      2026-12-17 for `onlicerystore-7862c`).
- [ ] `roles/{adminUid}` exists with `role: "admin"`, `active: true` for the admin account.
- [ ] `lib/firebase_options.dart` exists with your real project values
      (`projectId`, `apiKey`, `appId` not blank / not `YOUR_...`).
- [ ] `android/app/google-services.json` exists.
- [ ] `flutter doctor` shows Android toolchain OK and `flutter devices` lists an emulator
      or physical phone.
- [ ] `flutter pub get`, `flutter analyze` and `flutter test` are clean (**66 tests**).
- [ ] ORS API key is ready and passed with `--dart-define=ORS_API_KEY=...`.
- [ ] Starter catalog seeded by admin (or products added manually in `products`).
- [ ] Windows Developer Mode enabled if building with plugins on Windows.

---

## 10. Security notes and limitations

- **Totals are computed on the client.** `PricingService` computes the distance tier
  (Rs. 100/200/300), hidden weight surcharge (Rs. 0/50/100), hidden distinct-line surcharge
  (Rs. 0/25/50), subtotal and total. Rules enforce ownership, roles, statuses and allowed
  transition fields, but they do **not** verify the fee arithmetic. A production system
  would recompute totals in a trusted backend (Cloud Functions/server), which is
  explicitly out of scope for this course project (no paid plan).
- **No card data ever reaches Firebase.** Only `paymentMethod` (`"cod"` or `"card"`) is
  stored. Card number, PIN and CVV live only in memory in the payment form, are validated
  and discarded.
- **Hidden weight is UI-level.** Customers do not see `weightKg` or the surcharge
  breakdown in the app, but authenticated clients can read product documents containing
  `weightKg`. True secrecy would require server-side separation.
- **Roles are admin-write-only.** `roles/{uid}` is readable by the owner and admins, and
  only an admin can write it. The first admin document is created manually in the Console
  because no client may grant itself admin.
- **Rider order transitions are enforced twice.** `FirestoreOrderService` uses
  transactions and `firestore.rules` checks the same claim/return/deliver transitions and
  `blockedRiderIds`.
- **No Cloud Functions.** The project does not require a paid Firebase plan.
- **Old v1 orders.** Orders created by the earlier version may have `status: "locked"`;
  they are not migrated. New orders use `pending/assigned/delivered/cancelled`.
- `google-services.json` and `firebase_options.dart` contain non-secret project
  identifiers. Do not commit real service-account keys (none are created by this guide).

---

## 11. Troubleshooting

| Symptom | Fix |
|---|---|
| `Building with plugins requires symlink support` | Enable Windows Developer Mode (section 0) and re-run `flutter pub get`. |
| `firebase : command not found` | Use `npx --yes firebase-tools ...` or add npm global bin to PATH and reopen the terminal. |
| `flutterfire : command not found` | Add `%LOCALAPPDATA%\Pub\Cache\bin` to PATH, reopen terminal. |
| `dart` resolves to a non-Flutter SDK | Put Flutter's `bin` folder first in PATH, or use `flutter pub global ...`. |
| `[core/no-app] No Firebase App '[DEFAULT]' has been created` | `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` was not awaited in `main()` or `firebase_options.dart` still holds placeholder values. |
| `[firebase_auth/configuration-not-found]` | Email/Password provider is not enabled in Authentication > Sign-in method. |
| `[cloud_firestore/permission-denied]` on products | Product reads require a signed-in user; check Email/Password login and that `products` docs have `active: true` for customers. |
| `[cloud_firestore/permission-denied]` on admin actions | `roles/{adminUid}` missing or `active` not `true`; or old rules still deployed (redeploy section 6). |
| Admin signs in but sees customer menu | Create/verify `roles/{uid}` with `role: "admin"`, `active: true`; the app watches it live. |
| Rider sees pending forever | Admin must approve the application; check `riderRequests/{uid}.status == "approved"` and `roles/{uid}` exists with `role: "rider"`, `active: true`. |
| Rider app shows Account disabled | `roles/{uid}.active` or `riderRequests/{uid}.active` is `false`; admin can re-enable in Approved riders. |
| `[cloud_firestore/permission-denied]` when rider claims/returns | Order is no longer pending/assigned to that rider, rider is blocked, or rules were not redeployed. |
| `[cloud_firestore/unavailable]` / timeout | Device has no internet or Firestore database was not created (section 3). |
| Map picker shows "Map routing is not configured" | Run with `--dart-define=ORS_API_KEY=<key>`; rebuild after changing defines. |
| Map routing says check connection / retry | Device offline, ORS key invalid/rate-limited, or ORS unreachable; tap Retry. Checkout stays blocked until resolved. |
| Map tiles blank but routing works | OpenStreetMap tile host unreachable; check internet/firewall. |
| Gradle build fails after adding Firebase | Run `flutter clean`, then `flutter pub get`, and confirm `google-services.json` exists and the Google Services plugin is applied (section 5). |
