# Firebase Setup Guide (setup / reconfigure)

This project uses **Firebase Authentication (email/password)** and **Cloud Firestore**.
The Flutter side is already wired in `pubspec.yaml`; this guide covers the Firebase
Console clicks, FlutterFire configuration and rules deployment.

> This workspace was prepared on Flutter 3.47.7 / Dart 3.13.5. Firebase packages resolved to
> `firebase_core 5.3.0`, `firebase_auth 7.2.0`, `cloud_firestore 7.3.0`, `provider 6.1.6`.
>
> **This workspace is already connected** to Firebase project `onlicerystore-7862c`:
> `lib/firebase_options.dart` and `android/app/google-services.json` exist, the Google
> Services Gradle plugin is applied, and `.firebaserc` selects the project. You only need
> to re-run `flutterfire configure` if you move the project to a different Firebase project
> or machine. Before the demo, make sure **Email/Password** is enabled and the repository
> rules are published (section 6).

---

## 0. Prerequisites

- Flutter SDK working: `flutter doctor` shows **Android toolchain ✓** and a device/emulator.
- Android Studio installed (for the Android SDK + emulator). If `flutter doctor` reports
  "Unable to locate Android SDK", open Android Studio once, install the SDK via
  **Settings > Languages & Frameworks > Android SDK**, then run `flutter doctor --android-licenses`.
- A Google account for the Firebase Console.
- **Windows only:** enable Developer Mode (Settings > System > For developers, or run
  `start ms-settings:developers` and switch it on). Flutter needs symlink support to build
  projects that contain plugins; `flutter pub add` may print
  "Building with plugins requires symlink support" until this is enabled.
- Node.js 20+ (for the Firebase CLI) — or use `npx firebase-tools`.

---

## 1. Create the Firebase project

1. Open <https://console.firebase.google.com> and click **Create a project** (or "Add project").
2. Project name: `online-grocery-store` (any name works). Note the **project ID** Firebase
   generates for you (e.g. `online-grocery-store-1a2b3`).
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
   we deploy our own rules in step 6).
4. Click **Create**.

You do **not** need to create collections by hand. The app creates documents in
`users/{uid}`, `orders/{autoId}` and `complaints/{autoId}` on first write, and they appear
in the console after that.

---

## 4. Register the Android app

You can do this in the console, or let `flutterfire configure` (step 5) create it for you.
If you do it manually:

1. Project overview (gear icon) > **Project settings** > **Your apps** > Android icon.
2. **Android package name:** `com.example.onlinegrocerystore`
   (must match `applicationId` in `android/app/build.gradle.kts`).
3. App nickname: `Online Grocery Store` (optional). **Debug signing certificate SHA-1:** leave
   empty (only needed for Google/phone sign-in).
4. Click **Register app**. You can skip downloading `google-services.json` and skip the SDK
   instructions — `flutterfire configure` handles the file/Gradle wiring.

---

## 5. Install the CLIs and run `flutterfire configure`

Run these in a terminal (PowerShell or cmd):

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

1. **Select a Firebase project:** pick the project you created.
2. **Select platforms:** select **android** only (space toggles, Enter confirms).
3. **Android app:** if you registered the app in step 4, the CLI reuses it. Otherwise let it
   create a new Android app; accept the detected package name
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

> **Note about `firebase_options.dart`:** the finished `lib/main.dart` imports this file and
> calls `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`. Running
> `flutterfire configure` overwrites it with your real project values. If you use a different
> Firebase project, re-run the command and replace `android/app/google-services.json` too.

Re-run `flutterfire configure` whenever you add another Firebase product or platform. It is
safe to run again and overwrites `lib/firebase_options.dart` with the same project's values.

---

## 6. Deploy the Firestore security rules

The repository already contains:

- `firestore.rules` — the rules (owner-only profiles, create-only locked orders, write-only
  complaints, deny everything else).
- `firebase.json` — tells the Firebase CLI where the rules file is.

### Option A — Firebase CLI (recommended)

```powershell
# This workspace already has .firebaserc with the default alias set to
# onlicerystore-7862c. For a different project, first run:
#   firebase use --add

firebase deploy --only firestore

# (equivalent, rules only)
firebase deploy --only firestore:rules
```

Expected output ends with `✔  Deploy complete!`. If `.firebaserc` is missing, `firebase
use --add` creates it. Do **not** run `firebase init firestore` unless you want to recreate
files; if you do, keep the existing `firestore.rules` when prompted.

If you prefer not to use `firebase use --add`:

```powershell
firebase deploy --only firestore --project <your-project-id>
```

### Option B — Firebase Console

1. **Firestore Database > Rules** tab.
2. Replace the whole editor content with the content of `firestore.rules`.
3. Click **Publish**.

### Rules summary (what they enforce)

| Path | Create | Read | Update | Delete |
|---|---|---|---|---|
| `users/{uid}` | owner only | owner only | owner only | never |
| `orders/{id}` | owner only, `status == 'locked'` and `uid` must equal caller's uid | owner only | never | never |
| `complaints/{id}` | owner only, `text` string of 1..100 chars and `uid` must equal caller's uid | never | never | never |
| anything else | never | never | never | never |

"Owner only" always means `request.auth != null && request.auth.uid == <uid>`; there are
no blanket `request.auth != null` rules.

### Quick rules check in the Console

Firestore Database > **Rules** > **Rules Playground**:

- `get` `orders/test` as an unauthenticated user → **Denied**.
- `get` `users/someone-else` authenticated as your uid → **Denied**.
- `create` `complaints/c1` authenticated, with `uid` = your uid and `text` = 101 chars →
  **Denied**.
- `update` or `delete` `orders/anything` authenticated → **Denied**.

---

## 7. Pre-flight checklist before running the app

- [ ] Authentication > Sign-in method shows **Email/Password: Enabled**.
- [ ] Firestore Database exists and shows your deployed rules (not "production mode" default
      rules, which deny everything).
- [ ] `lib/firebase_options.dart` exists with your real project values
      (`projectId`, `apiKey`, `appId` not blank / not `YOUR_...`).
- [ ] `android/app/google-services.json` exists.
- [ ] `flutter doctor` shows Android toolchain OK and `flutter devices` lists an emulator
      or phone.
- [ ] `flutter pub get`, `flutter analyze` and `flutter test` are clean (49 tests).

---

## 8. Security notes and limitations

- **Totals are computed on the client.** The order document stores subtotal, flat delivery
  fee, total, etc. computed by `PricingService`. Rules verify ownership and the `"locked"`
  status, but they cannot verify that the prices/totals are correct. A real store would
  recompute totals in a trusted backend (Cloud Functions) — explicitly out of scope for
  CS-281 (documented in the README).
- **No card data ever reaches Firebase.** Only `paymentMethod` (`"cod"` or `"card"`) is
  stored. Card number, PIN and CVV live only in memory in the payment form, are validated
  and discarded.
- **Complaints are write-only for clients.** No screen reads complaints; staff would use the
  Firebase Console / Admin SDK.
- `google-services.json` and `firebase_options.dart` contain non-secret project identifiers.
  Do not commit real service-account keys (none are created by this guide).

---

## 9. Troubleshooting

| Symptom | Fix |
|---|---|
| `Building with plugins requires symlink support` | Enable Windows Developer Mode (see section 0) and re-run `flutter pub get`. |
| `firebase : command not found` | npm global bin is not on PATH; reopen the terminal or use `npx firebase-tools ...`. |
| `flutterfire : command not found` | Add `%LOCALAPPDATA%\Pub\Cache\bin` to PATH, reopen terminal. |
| `dart` resolves to a non-Flutter SDK | Put Flutter's `bin` folder first in PATH, or use `flutter pub global ...`. |
| `[core/no-app] No Firebase App '[DEFAULT]' has been created` | `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)` was not awaited in `main()` or `firebase_options.dart` still holds placeholder values. |
| `[firebase_auth/configuration-not-found]` | Email/Password provider is not enabled in Authentication > Sign-in method. |
| `[cloud_firestore/permission-denied]` | Rules not deployed (step 6) or the document's `uid` does not match the signed-in user. |
| `[cloud_firestore/unavailable]` / timeout | Device has no internet or Firestore database was not created (step 3). |
| Gradle build fails after adding Firebase | Run `flutter clean`, then `flutter pub get`, and confirm `google-services.json` exists and the Google Services plugin is applied (step 5). |
