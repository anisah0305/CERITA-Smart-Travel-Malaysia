# Smart Travel Malaysia V2 — Lesson 01: Premium Register + Login

This is a **fresh, separate starter project**. Keep your old `smart-travel-malaysia` folder untouched.

## What is actually coded

- Flutter premium dark navy/teal travel design, scenic Langkawi hero, animation, responsive phone/tablet layout.
- Two-stage registration: (1) name/email/password/confirmation + privacy notice; (2) interactive interest cards + typical trip budget and duration.
- Password strength indication and front-end validation. Password visibility toggles.
- Real Node.js registration, password hashing (`bcryptjs`), unique email protection, secure JWT sign-in, login error handling, and 15-minute rate limits / account lockout.
- MySQL user and preference tables, secure token storage on Android, session restoration and logout.
- Completion screen clearly labelled as the end of Lesson 1 (future ExploreQuest features not deceptively presented as finished).
- Automated backend validator tests; Dart form-validator tests.

**Not included yet:** password-reset emails, email verification, Google/Facebook login, payment credits, production-grade privacy compliance, destination AI, or the completed home/itinerary/ExploreQuest modules. The app uses real APIs and database persistence for registration only. Do not use real passwords that you reuse elsewhere while testing.

## Folder structure

```text
SmartTravel_V2_Register/
├── flutter_app/
│   ├── pubspec.yaml
│   ├── lib/
│   │   ├── main.dart
│   │   ├── core/api_service.dart
│   │   ├── core/travel_theme.dart
│   │   ├── core/validators.dart
│   │   ├── widgets/travel_ui.dart
│   │   └── screens/{register_screen,login_screen,home_preview_screen}.dart
│   ├── android/app/src/debug/AndroidManifest.xml
│   └── test/validators_test.dart
├── backend/
│   ├── package.json
│   ├── .env.example
│   ├── src/{server,validators}.js
│   └── test/validators.test.js
└── database/schema.sql
```

## Before you start

You need **Flutter, Android SDK/emulator, Node.js and MySQL Server 8.x**. MySQL MUST be installed and running. Installing MySQL Installer is not the same as installing and starting MySQL Server.

Your existing emulator can reach the Windows computer via `http://10.0.2.2:4000`, **not** `localhost`.

Save everything on **Drive D** because Drive C has limited free space.

## Step 1 — Extract the ZIP to drive D

Example final folder:

```text
D:\SmartTravelMalaysiaV2\
  flutter_app\
  backend\
  database\
  START_HERE.md
```

Be sure `flutter_app\lib\main.dart` exists.

## Step 2 — Create database with MySQL Workbench

Start MySQL Server service in Windows first (`Services` → `MySQL80` or your installed service name → Start).

Open **MySQL Workbench**, connect to MySQL and open `D:\SmartTravelMalaysiaV2\database\schema.sql`.

Click **Execute** (lightning icon). You should see a database named `smart_travel` with tables `users` and `preferences`.

The script uses `CREATE TABLE IF NOT EXISTS`; it does not delete your existing users or data if you're reusing the original FYP database. If the existing tables have been customized, review the schema before use.

If MySQL Server is not installed yet, do not try to register until you complete its installation.

## Step 3 — Configure and start Node.js

Open **VS Code terminal → PowerShell**:

```powershell
cd 'D:\SmartTravelMalaysiaV2\backend'
Copy-Item .env.example .env
notepad .env
```

Edit these values in `.env`:

```dotenv
MYSQL_USER=root
MYSQL_PASSWORD=YOUR_REAL_MYSQL_PASSWORD
MYSQL_DATABASE=smart_travel
JWT_SECRET=CHOOSE_A_LONG_RANDOM_PRIVATE_STRING_OF_32_OR_MORE_CHARACTERS
```

`JWT_SECRET` MUST be your own secret, and must not start with `REPLACE_WITH_`. Don't share `.env` with anyone. For a future deployed app, use a dedicated MySQL account with limited privileges rather than `root`.

Run:

```powershell
npm install
npm test
npm run dev
```

**Leave this terminal open.** You should see:

```text
Smart Travel Malaysia V2 API running on http://localhost:4000
```

On your **Windows browser**, open:

`http://localhost:4000/api/health`

You should see `"ok": true`. If not, fix MySQL/database credentials before moving on. If port 4000 is already used by the older Smart Travel backend, stop the old Node process first; you cannot start both on the same port.

## Step 4 — Set up Flutter app

Open a **second VS Code PowerShell terminal**:

```powershell
cd 'D:\SmartTravelMalaysiaV2\flutter_app'
flutter create . --platforms=android --project-name smart_travel_malaysia
flutter pub get
flutter test
flutter analyze
```

`flutter create .` adds Android scaffolding, while your provided `lib/` and `pubspec.yaml` should remain. Verify that `lib/main.dart` is still the multi-file V2 version if Flutter regenerates anything.

The supplied `android/app/src/debug/AndroidManifest.xml` allows local HTTP on **debug builds only**. Release builds should use a valid HTTPS endpoint. Flutter's generated app may also add its own debug manifest; keep the `<application android:usesCleartextTraffic="true" />` line for emulator testing.

Open Android Studio → Device Manager → start your Pixel 7 emulator. Then:

```powershell
$env:GRADLE_USER_HOME = 'D:\Android\Gradle'
flutter devices
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:4000
```

If your emulator ID differs from `emulator-5554`, use the ID printed by `flutter devices`.

## Step 5 — Test the complete registration

1. On Register, enter a new full name, valid email and password containing at least one letter, one number, and 8 or more characters.
2. Confirm password, open privacy notice, select checkbox and tap **Continue**.
3. Select your preferred interests, set budget and number of days, tap **Create my account**.
4. You should see **Welcome aboard**. Tap **Enter Smart Travel**.
5. Tap **Log out**. On the Register screen, tap **Log in** to sign back into the same account.
6. Close and relaunch the app. The saved session should bring you back to the completion screen (unless the token has expired).

Run these optional verification queries in MySQL Workbench:

```sql
USE smart_travel;
SELECT id, name, email, created_at FROM users ORDER BY id DESC LIMIT 10;
SELECT user_id, interests, budget, duration_days
FROM preferences ORDER BY updated_at DESC LIMIT 10;
```

**Important:** a profile might be created even if preference saving temporarily fails. The app displays a **Retry saving interests** action without creating another account.

## Error guide

| Issue | What to check |
|---|---|
| `Cannot reach the server` | Start the Node.js backend, use `http://10.0.2.2:4000` in Android emulator, verify local HTTP permission. |
| `/api/health` fails | MySQL service, `.env` MySQL password, schema import, port 4000. |
| `This email is already registered` | Log in with that email or use a different test email. |
| `Account temporarily locked` | Wait 15 minutes after repeated incorrect passwords. |
| Picture missing | Internet connection; a built-in gradient illustration appears instead. |
| Flutter build error | Run `flutter doctor`, then `flutter pub get` and `flutter analyze`; share the exact error. |
| `flutter_secure_storage` plugin error | Do a full restart (`flutter run`, not hot reload) after `flutter pub get`. |
| Emulator using C drive | Keep Gradle cache at `D:\Android\Gradle`, and check Android SDK/AVD directory settings. |

## Photo attribution and license

The remote Langkawi beach image is by **Anton Zelenov**, `Langkawi beach.jpg`, via Wikimedia Commons. Photo is under **CC BY-SA 3.0**. Attribution is displayed in the image and detailed here.

- Source: https://commons.wikimedia.org/wiki/File:Langkawi_beach.jpg
- License: https://creativecommons.org/licenses/by-sa/3.0/

The app crops the image for different screen sizes and overlays a gradient; abide by license obligations when redistributing adapted images or screenshots.

## Why this project can work with your earlier backend

The Flutter endpoints follow the older Smart Travel FYP API contract:

```text
POST /api/auth/register      {name, email, password}
POST /api/auth/login         {email, password}
GET  /api/me                 Authorization: Bearer <token>
PUT  /api/preferences        {interests, travel_style, budget, duration_days}
```

The included Node backend focuses only on accounts and preferences so it is easier to learn. Your older backend has additional hotel, itinerary and recommender endpoints; **don't overwrite it**. Later we can port the polished Flutter screens to your full older backend and add ExploreQuest.

## Coming next (not implemented yet)

**Lesson 02** — Premium Home Dashboard: immersive destination photos, animated discovery cards, recommended locations, floating bottom navigation and Quick Adventure shortcut.

**Lesson 03** — ExploreQuest: Quick Adventure and Turn My Itinerary Into an Adventure.
