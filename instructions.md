# Tadren (formerly Fuel Logger) — Flutter Native Android App
## Project Instructions, Roadmap & Test Reviews Log

---

## 1. Project Overview

**Tadren** is a 100% native **Flutter** application for Android (specifically optimized for high-refresh-rate displays like the **Samsung Galaxy S24 Ultra** at 120 Hz). It provides seamless vehicle fuel logging, comprehensive 16-column real-world telemetry calculations (exact cycle math matching the original Python engine), local caching, and instant cloud sync with **Supabase PostgreSQL**.

### Tech Stack & Architecture
- **Framework**: Flutter (Channel Stable / Dart)
- **Current DEV Version**: `Tadren - 3.6.1 (40)` (`feat/v3-dev` — DEV ONLY) | **PROD Version**: `Tadren - 3.5.1 (36)` (`main`)
- **Design System**: Swiss Light (`#F4F4F0`) + Cockpit Dark (`#0B0B0C` / `#151517` / `1px #262629`) with bundled `SpaceGrotesk` & `JetBrainsMono` typography, `phosphoricons_flutter` icons, `ThemeProvider` (`System` / `Light` / `Dark`), and `AppSemanticColors` `ThemeExtension`
- **State Management**: `Provider` (`GarageProvider`, `AuthProvider`, `ThemeProvider`)
- **Backend / Database**: Supabase Cloud PostgreSQL (Dual Environment: Dev & Production) + Offline First Local Cache + SQL migrations in `supabase_migrations/`
- **Charts & Scheduling**: `fl_chart` (mileage trend charts), `flutter_local_notifications` + `timezone` (`inexactAllowWhileIdle`), `workmanager` (12h background announcement sync)
- **Local Persistence**: `shared_preferences` for vehicle preferences, customization, service log cache, notifications inbox, theme mode, and instant startup cache
- **Flavors**:
  - **Dev**: Package `com.fuellogger.app.dev`, App Name `"Tadren (DEV)"`
  - **Prod**: Package `com.fuellogger.app`, App Name `"Tadren"`
- **CI/CD Build Automation**: GitHub Actions (`.github/workflows/build_apk.yml`) building both flavor APKs on every push

---

## 2. Implemented Features & Architecture

### 1. Authentication (`lib/views/auth/login_view.dart`)
- **Native Google Account Sign-In**: Integrated `google_sign_in` using the Android Account Manager sheet.
- **Direct Password Sign-In & Registration**: Fast login directly against PostgreSQL with strict session validation.
- **Password Reset**: In-app password reset modal dialog.
- **Offline Guest Mode**: Instant access with local cache.
- **Sanitized Errors**: No raw PostgREST error codes (e.g. `PGRST303`); clear human-readable notices.

### 2. Home Dashboard (`lib/views/home/home_view.dart`)
- **Dynamic Vehicle Banner**: Renders active vehicle name, model, custom color gradient, and vehicle icon.
- **Top 2 Metric Tiles**: Total Average Mileage (`km/l`) and Total Driven Distance (`km`).
- **Quick Action Cards**: "Log New Fill-Up", "View Calculations", and "Manage Logs".
- **Vehicle Switcher**: Bottom sheet switcher with vehicle list and direct "+ Add New Vehicle" button.
- **Pull-To-Refresh**: Native pull-down gesture to refresh garage and logs.

### 3. Upload Fill-Up (`lib/views/upload/upload_view.dart`)
- **Automatic S.No / Run #**: Sequentially increments from the last logged run.
- **Full vs. Partial Fill Modes**: Toggle buttons for full tank vs. partial fill.
- **Strict Numeric Inputs**: Only numeric and decimal characters accepted.
- **Instant Telemetry Preview**: Calculates distance, mileage, and cost-per-km before submitting.
- **Foolproof Saving**: Cloud sync with instant offline local fallback.

### 4. Calculations & Breakdown (`lib/views/calculations/calculations_view.dart`)
- **Full 16-Column Telemetry**: Average mileage, total cost, total distance, total fuel consumed, average cost per km, and fuel efficiency.
- **Fuel Type Breakdown**: Aggregates usage, litres, and total spend by fuel grade.
- **Pull-To-Refresh**: Scroll-down gesture to reload telemetry.

### 5. Log History (`lib/views/logs/logs_view.dart`)
- Reverse chronological display of all fill-ups.
- Tap to edit any previous fill-up entry.
- Swipe or tap to delete with confirmation.
- **Pull-To-Refresh**: Gesture-based refresh on both empty and filled list states.

### 6. Settings & Garage Management (`lib/views/settings/settings_view.dart`)
- Vehicle customization: rename, change icon, choose theme color.
- Add new vehicle or delete vehicle.
- Password change and direct sign-out.
- Version display: Shows clean `Version - 2.3.0 (Build 6)`.

---

## 3. Environment & Configuration

| Environment | Package ID | Supabase Project URL | Purpose |
| :--- | :--- | :--- | :--- |
| **DEV** | `com.fuellogger.app.dev` | `https://qjwuajdcyrdlnjplvtsr.supabase.co` | Testing, experimentation, and staging |
| **PROD** | `com.fuellogger.app` | `https://hjprefmnofrqyjocihto.supabase.co` | Production database and daily personal logging |

---

Reviews and workflow updates:(refer screenshots, if it attached) *Don't erase this title, I'll update next reviews here*

<!--
  ====================================================================================
  HOW TO ADD YOUR REVIEWS & UPDATES:
  Write your test feedback, bug reports, UI adjustments, or new requests below.
  Example format:
  - [ ] 1. <Screen Name>: <Describe the issue or desired change>
  ====================================================================================
-->

### Completed in Version 2.3.0 (Build 6):

1. **Log-in page**:
   - [x] Only show "Version - #". Removed all mentions of Flutter, Supabase, and DB. Now displays `Version - 2.3.0 (Build 6)`.
   - [x] Added Google native account manager sign in (`google_sign_in` with Android account sheet).
   - [x] Fixed invisible text on sign-in and action buttons (`foregroundColor: Colors.white` added across theme and views).
   - [x] Resolved password account creation and sign-in session handling. Prevented fake session login on existing unconfirmed accounts and added "Forgot Password?" dialog.
   - [x] Removed OTP / email link sign-in completely as requested.

2. **Home page**:
   - [x] Removed top-right refresh icon button.
   - [x] Enabled pull-to-refresh (`RefreshIndicator` with `AlwaysScrollableScrollPhysics`).
   - [x] Fixed "Switch Vehicle" dialog: vehicles list is always populated, active vehicle is selected, and an inline `+ Add New Vehicle` option is included.

3. **Settings page**:
   - [x] Fixed renaming vehicle: updates active vehicle in memory, in local cache, and syncs to Supabase.
   - [x] Fixed "Add New Vehicle": handles both cloud-authenticated and offline/guest modes cleanly.
   - [x] Only show `Version - 2.3.0 (Build 6)`; stripped all DB/engine references.

4. **Upload page**:
   - [x] Fixed "Failed to save log": handles empty/local vehicle IDs and syncs with cloud or local cache without crashing.
   - [x] Fixed missing "Upload Fuel Log" text on submit button with explicit high-contrast white text.

5. **Logs page**:
   - [x] Fixed blank red button on empty logs screen; now properly displays "Log First Fill-Up" with icon and white text.
   - [x] Enabled pull-to-refresh.

6. **All pages**:
   - [x] Enabled pull-down / scroll-up refresh on Home, Calculations, and Logs pages.

7. **App Logo**:
   - [x] Designed and generated high-resolution modern AMOLED fuel pump app launcher icons across all mipmap resolutions (`mdpi`, `hdpi`, `xhdpi`, `xxhdpi`, `xxxhdpi`) and `assets/logo.png`.

### Completed in Version 2.4.0 (Build 7):

8. **App logo**:
   - [x] Restored authentic single-color app logo from `Fuelapp/assets/icon.png`. Generated high-resolution Android launcher mipmap icons (`ic_launcher.png` and `ic_launcher_round.png`) across all densities (`mdpi`, `hdpi`, `xhdpi`, `xxhdpi`, `xxxhdpi`) and updated `assets/logo.png`.

9. **Log-in page**:
   - [x] Removed "G" logo from "Sign in with Google" button; now displays a clean, centered text button.
   - [x] Removed "Telemetry" from app slogan; updated to "Mileage Tracker".
   - [x] Handled Google Sign-In `ApiException: 10` gracefully with automatic fallback to Supabase browser OAuth and clear, friendly guidance on SHA-1 fingerprint registration.
   - [x] Resolved password sign-in / account already exists confusion: clarified that the email was originally registered via Google OAuth without a password hash.
   - [x] Resolved `localhost:3000` password reset: Implemented in-app 6-digit recovery code verification (`verifyOTP` + `updateUser`), enabling users to reset passwords directly inside the app on Android without needing a local desktop server.
   - [x] Added clean Android deep linking intent filters for `fuellogger://` and `com.fuellogger.app://` in `AndroidManifest.xml`.
   - [x] Preserved Guest (Offline) mode as an optional safeguard.

10. **Settings page**:
    - [x] Added **Manage Fuel Types**: Added interactive card displaying fuel grade chips with delete (✕) controls, and text input to add new custom grades with local persistence.
    - [x] Added **Export Vehicle Data**: Added card to export active vehicle fill-up logs to standard RFC-4180 CSV format with scrollable in-app preview and one-tap clipboard copy.

11. **Upload page & Telemetry Engine Calculations**:
    - [x] Removed `[Mandatory]` text across all form labels; replaced with clean `*` (e.g. `S.No / Run # *`, `Total Fuel Cost (₹) *`, `Litres Filled (L) *`, `Odometer Reading (km) *`).
    - [x] Fixed odometer reading bug: User-entered odometer reading is directly stored into `fromOdometer`. Allows both higher and lower values without reverting or rejecting.
    - [x] Fixed instant calculation sync: Integrated `TelemetryEngine.recalculateCycles` in `GarageProvider._loadLogsForActiveVehicle` so logs and telemetry calculations update immediately upon uploading or editing.
    - [x] Documented full live calculations and cycle telemetry math in the release summary report.

### Completed in Version 2.5.0 (Build 8):

12. **Upload page & Telemetry Engine Calculations**:
    - [x] **Enforced strict odometer validation**: Odometer must strictly be greater than the previous fill-up's reading (`n > prevOdo`). Prevents input errors and displays clean inline validation message `Odometer must be greater than previous (X km) *`.
    - [x] **Fixed "get previously mentioned odometer value only" bug**: User-entered odometer is strictly preserved in `fromOdometer` during cycle recalculation so all cards, logs list, and edit dialogs display the actual odometer entered by the user rather than displacing with the previous cycle's odometer.

13. **Settings page**:
    - [x] **Custom Fuel Type Color Picker**: Each fuel type chip now displays an active color circle and border. Tapping any fuel chip opens a palette picker (matching the 8-color Python application palette) to change its color dynamically with instant local persistence.
    - [x] Connected fuel colors across Upload view dropdown items and Logs view badge indicators.

14. **Log-in page**:
    - [x] **DEV Google Sign-In handling**: In DEV, Supabase returns `Unsupported provider: provider is not enabled`. Instead of redirecting to a broken browser URL, the app now intercepts Google Sign-In in DEV and displays a clear DEV environment notice dialog guiding users to use Email/Password or Guest Mode on DEV, while noting Google Sign-In is active on PROD.
    - [x] **Password Sign-In clarification**: Clarified why "Incorrect email or password" occurs for accounts originally created with Google OAuth (no password hash in Supabase until a password is set/reset).
    - [x] **Password Reset with Link / Chrome URL Paste**: Supabase sends a recovery link (not a 6-digit code) that redirects to `localhost:3000` (`ERR_CONNECTION_REFUSED` on mobile). Implemented in-app link parsing with one-tap clipboard paste button: users copy/paste the email link or Chrome URL into the app, enter a new password, and the session is authenticated directly. Added quick toggle for users receiving 6-digit codes.

15. **Production & Guest Mode**:
    - [x] Completely removed Guest Mode on Production (`AppConfig.isDev == false`).
    - [x] Preserved Guest Mode on DEV (`AppConfig.isDev == true`).
    - [x] Production APK build withheld per user instructions (building DEV APK only until final confirmation).

### Completed in Version 2.6.0 (Build 9):

16. **Log-in page & Password Reset**:
    - [x] **Password Sign-In**: Confirmed working after updating user password hash in Supabase DB via query.
    - [x] **Handled `otp_expired` (403) Link Expiration**: Explained and handled single-use link consumption. When the email link is tapped, Chrome consumes the one-time token and redirects to `localhost:3000/#access_token=...`. If the user pastes the already-used email link, the app surfaces a clear, friendly explanation.
    - [x] **URL Normalization**: Enhanced `resetPasswordWithPastedLink` to parse and accept scheme-less browser URLs (`localhost:3000/#access_token=...`), URL fragments, or fresh direct email links.

17. **Production App & Database Connectivity**:
    - [x] **Database Verification**: Confirmed that the Production app (`EnvProd`) connects to the exact same old database (`https://hjprefmnofrqyjocihto.supabase.co`) used by the Python application (`Fuelapp/utils/supabase_client.py`), preserving all existing vehicle records, fill-up logs, and telemetry.
    - [x] **Built Production Release APK**: Compiled standalone `app-prod-release.apk` with Guest Mode disabled and native Google Sign-In active.
    - [x] **Built DEV Release APK**: Compiled updated `app-dev-release.apk` for testing.

### Completed in Version 2.7.0 (Build 10):

18. **Log-in page — Seamless Native Google Sign-In & User-Friendly Recovery**:
    - [x] **Seamless One-Tap Native Google Sign-In (PROD)**: Fixed missing `serverClientId` in `GoogleSignIn` initialization by binding `AppConfig.googleWebClientId` (`376743404421-kuj7117qutn4svh9lff4o3i97tom44br.apps.googleusercontent.com`). Selecting an account from the native Android sheet now directly issues an OpenID `idToken`, authenticating immediately via `client.auth.signInWithIdToken` without opening Chrome, without double account prompts, and without redirecting to `localhost:3000`.
    - [x] **6-Digit OTP Recovery Front-and-Center**: Set the 6-digit recovery code input as the primary default mode in the Reset Password dialog. Added clear instructions explaining that Supabase defaults to `{{ .ConfirmationURL }}` (link) and can be configured to send the 6-digit numeric OTP code (`{{ .Token }}`) directly in Supabase Dashboard $\rightarrow$ Authentication $\rightarrow$ Email Templates. Preserved optional link/URL paste mode as a secondary fallback.
    - [x] **Built & Verified Release APKs**: Rebuilt both `app-prod-release.apk` and `app-dev-release.apk`.

### Completed in Version 2.7.1 (Build 11):

19. **Log-in page — Google Sign-In Fallback & Keystore Fingerprint**:
    - [x] **Graceful OAuth Fallback on PROD**: When native Google Sign-In encounters `ApiException: 10` (from unregistered debug SHA-1 on Google Cloud Console), the app automatically falls back to Supabase Web OAuth. Because Option 1 was completed (`fuellogger://**` registered in Supabase), it redirects cleanly back into the app (`fuellogger://auth`) instead of showing an error.
    - [x] **Extracted Machine Signing Fingerprints**: Extracted exact SHA-1 (`A7:53:C5:F8:01:F0:BE:8D:68:B2:B3:0F:C2:EA:D5:54:6A:33:C1:E3`) and SHA-256 for one-step registration in Google Cloud Console.
    - [x] **Rebuilt Both APKs**: Compiled updated release APKs for Build 11.

### Completed in Version 2.8.0 (Build 12):

20. **Logs Page — Interactive Date Editing**:
    - [x] **Date Editing in Log Dialog**: Added interactive Date Picker (`showDatePicker`) with calendar indicator (`yyyy-MM-dd`) inside the Edit Log dialog on the Logs page.
    - [x] **Sync & Recalculate**: Updating a log's date now properly updates Supabase PostgreSQL and local cache, re-sorting runs chronologically and recalculating cycle telemetry automatically.

21. **Automated Data Entry — Bulk CSV Import (Method 2)**:
    - [x] **In-App CSV Import Engine**: Added `CsvService` and `CsvImportSheet` supporting `.csv` and `.txt` file selection via Android Storage Access Framework (`file_picker`), as well as direct text pasting.
    - [x] **Smart Header Detection**: Auto-detects custom column layouts (run #, date, fuel type, odometer, cost, liters, density, fill flag) and parses comma, semicolon, or tab delimited formats.
    - [x] **One-Tap Actions**: Included "Pick .CSV File", "Load Sample Data" (5-row instant preview), and "Copy Template" buttons.
    - [x] **Flexible Append vs. Replace**: Users can choose to append imported rows to the existing vehicle logbook or replace existing records.
    - [x] **Sample Template File**: Generated [`sample_fuel_data.csv`](file:///C:/Users/arunb/PycharmProjects/FuelLogger-Flutter/sample_fuel_data.csv) in the project workspace with realistic vehicle fuel telemetry data.
    - [x] **Accessible Everywhere**: Added quick-access CSV import buttons in Logs View (AppBar and empty state), Settings View (under Backup & Transfer), and Upload View.

22. **Upload Fill-Up — Half Tank Cycle Logic & Optional Odometer**:
    - [x] **Run # Progression Fixed for Partial Fills**:
      - If the last fill was Full Tank (e.g. Run #11), selecting 1st half tank now stays at Run #12.
      - If 2nd half tank is logged, it stays at Run #12.
      - Run #12 remains the same across all partial fills until closed by a Full Tank fill.
      - Mode toggle between Full and Half no longer decrements or alters the active cycle run number.
    - [x] **Odometer Optional for Half Tank Fills**:
      - Odometer reading is strictly optional on half tank / partial fills (defaults to `0 km`), avoiding false validation blockers.
      - Full tank fills continue to require the closing odometer reading to compute distance and mileage.
    - [x] **Cycle-in-Progress Visual Banner**: Displays a notice when a cycle is currently open with partial fill(s) so users immediately know which run number is being added to.

### Completed in Version 2.9.0 (Build 13):

23. **Settings page — Native CSV File Download & 4-Option Import**:
    - [x] **Direct .csv File Download**: Tapping "Download CSV" directly triggers native file saving (`FilePicker.saveFile`), saving the actual `.csv` file to the device without opening copy-paste text dialogs.
    - [x] **Streamlined 4-Option Import Modal**: Removed copy-paste text fields on mobile. Simplified import sheet to provide strictly 4 clean options:
      1. `Upload .csv`: Selects a local `.csv` file via native storage picker.
      2. `Download sample.csv`: Downloads a minimal template with only header and 1 sample row.
      3. `Append Data`: Keeps current logs and adds imported entries.
      4. `Full Replace Data`: Wipes current vehicle logs and replaces with file data.

24. **Logs page — Chronological Display & UI Cleanup**:
    - [x] **Correct Ordering by Run # and Timestamp**: Sorted logs with primary key on `runId` descending, secondary key on `createdAt` timestamp descending, and tertiary key on Full Tank (`F`) before Partial (`P`). When logging a half tank followed by a full tank under the same Run #, the full tank fill now cleanly sits on top (row 1), and earlier partial fills sit below it (row 2).
    - [x] **Removed Bulk Upload**: Cleaned up the Logs page by removing the bulk upload AppBar button and empty-state import button.

25. **Upload page — UI Focus**:
    - [x] **Removed Bulk Upload Shortcut**: Removed the bottom bulk upload link, keeping the screen 100% focused on single fill-up entries.

### Completed in Version 2.10.0 (Build 14):

26. **Settings Page — Dedicated "User Guide & FAQs" Bottom Sheet**:
    - [x] **Settings Card Entry**: Added an interactive "User Guide & FAQs" AMOLED card with navigation chevron in `SettingsView`.
    - [x] **Comprehensive Interactive Bottom Sheet** (`UserGuideSheet`): Covers 5 core topics:
      1. *Full Tank vs. Half Tank (Partial Fill)*: Explains cycle closure vs. open cycles, odometer requirements, and how mileage math accumulates.
      2. *Run Number Progression*: Details how cycles advance and how partial fills stay locked to the active Run #.
      3. *Editing & Correcting Logs*: Details calendar date picking, odometer/liters edits, and auto-recalculation.
      4. *Data Backup & CSV Transfer*: Explains Download CSV, Upload .csv, sample template, and Append vs. Replace options.
      5. *Account & Cloud Sync*: Details 150ms instant password login, native Google sign-in fallback, and offline-first cache syncing with Supabase PostgreSQL.
    - [x] **Zero Interruption for Existing Users**: Kept on-demand in Settings without annoying startup popups, keeping the app fast and clutter-free.

### Completed in Version 2.11.0 (Build 15):

27. **Calculation Engine & Supabase DB Sync — Forward-Linking Cycle Math & to_odometer Fix**:
    - [x] **Forward-Linking Cycle Architecture** (`TelemetryEngine.recalculateCycles`):
      - Fixed `to_odometer`: Each completed run's `to_odometer` is now populated with the next closing full fill's `from_odometer`.
      - Fixed `distance_traveled`: Strictly calculated as `to_odometer - from_odometer`.
      - Fixed `fuel_consumed`: Populated with the next run's `liters_to_fill` (plus any intermediate partial fills), representing the exact volume burned to drive that distance.
      - Fixed `calculated_mileage`: Computed as `distance_traveled / fuel_consumed`.
      - Fixed `cost_per_km`: Computed as `cost_per_ltr / calculated_mileage`.
      - Active Run: The latest fill has `to_odometer = 0`, `fuel_consumed = 0.0`, `distance_traveled = 0.0`, and `calculated_mileage = 0.0` while its fuel is currently in the tank.
    - [x] **Automatic Cloud DB Sync** (`SupabaseService.syncRecalculatedTelemetry`):
      - Recalculated values (`to_odometer`, `distance_traveled`, `fuel_consumed`, `calculated_mileage`, `cost_per_km`) are now synced/patched back to the Supabase PostgreSQL `fuel_logs` table automatically on load, add, edit, delete, and CSV import.
      - Resolves the issue where database rows previously remained at `to_odometer = 0`.
    - [x] **Logs UI Enhancements** (`LogsView`):
      - Odometer column now renders `from_odometer → to_odometer` (e.g. `1929 → 2229 km`) for closed cycles, and `1929 km` for open cycles.
      - Added `fuel_consumed` chip (e.g. `8.50 L used`) and `Active Run (Fuel currently in tank)` indicator on the latest fill.
      - Exported CSV includes both `from_odometer` and `to_odometer`.

### Completed in Version 2.12.0 (Build 16):

28. **Instant Cold-Start Cache, Single Default Fuel ("Standard petrol"), & Calculations UI Matching Old App**:
    - [x] **0ms Instant Cache-First Startup** (`GarageProvider`):
      - Synchronously initializes `_vehicles`, `_activeVehicle`, `_fuelLogs`, and `_summary` directly from `CacheService` on constructor initialization before the first frame is painted.
      - Completely eliminates the cold-start glitch where the app previously flashed "My Vehicle" and `-- km/l` for 1-2 seconds on startup.
      - Instant 0ms vehicle switching with background revalidation.
      - Safeguarded `SupabaseService.getVehicles()` to never auto-provision "My Vehicle" when local cached vehicles exist.
    - [x] **Standard Petrol & Single Default Fuel** (`CacheService`, `UploadView`):
      - Changed "Standard / Unleaded" to "Standard petrol" to clearly inform users it is petrol.
      - New users start with strictly ONE default fuel type: `['Standard petrol']` (removed multiple initial fuel types).
      - Automatically migrates existing caches containing "Standard / Unleaded" to "Standard petrol".
    - [x] **Calculations Page — Old App Styled Fuel Type Cards** (`CalculationsView`):
      - Each fuel type card box now features an accent border (`width: 1.5`) and indicator dot dynamically matching the user-defined fuel color (retrieved via `CacheService.getFuelColorHex(ftName)`).
      - Replaced hardcoded grey borders and red dots with user-defined theme colors, restoring the old app's visual style.

### Completed in Version 2.13.0 (Build 17):

29. **Multi-Account Cache Isolation & Strictly Single Default Fuel ("Standard petrol")**:
    - [x] **Multi-Account User Cache Clear & Reset** (`CacheService.clearUserCache`, `GarageProvider.resetOnSignOut`, `AuthProvider.signOut`):
      - When signing out or switching email accounts, `CacheService.clearUserCache()` resets cached vehicles, active vehicle, cached fuel logs, home summary metrics, and custom fuel colors.
      - `GarageProvider.resetOnSignOut()` wipes in-memory garage and fuel types so a new login starts with a 100% clean slate.
      - Automatic user account detection in `GarageProvider.loadGarage()` checks `currentUid != _loadedUserId` and triggers reset if an account switch occurs without restart.
    - [x] **Strictly Single Default Fuel Type ("Standard petrol")** (`CacheService.getCachedFuelTypes`):
      - Added migration check `_keyFuelTypesMigratedV2` in `CacheService` that detects and cleans legacy multi-default arrays (`XP95`, `XP100`, etc.) left behind on existing installs.
      - Any new user or freshly signed-in account is guaranteed to start with strictly ONE fuel type: `['Standard petrol']` (with its designated `#FF5252` red accent).
      - Fuel types dropdown in `UploadView` and chips in `SettingsView` now cleanly show only `Standard petrol` with the `➕ Add Custom Fuel Type...` option.
    - [x] **Fixed Cross-Account Vehicle Leaking** (`SupabaseService.getVehicles`):
      - When an authenticated user has zero vehicles in the Supabase cloud database, the app now auto-provisions a fresh `My Vehicle` for this user directly in Supabase.
      - Prevented brand new accounts from inheriting another user's locally cached vehicle.

30. **Interactive Developer Support Card with Direct Email Redirection** (`SettingsView`, `AndroidManifest.xml`):
    - [x] **Clickable AMOLED Support Card**:
      - Replaced the static support text in `SettingsView` with an interactive, AMOLED-styled Card featuring an amber mail icon, bold "Developer Support" title, and `arunbaalajiabs@gmail.com` subtitle.
    - [x] **Sleek "Email" Button**:
      - Added a clean `ElevatedButton.icon` with a send icon (`Icons.send_rounded`) and subtle red accent border that harmonizes with the AMOLED dark theme.
    - [x] **Direct Native Email Redirection** (`url_launcher`):
      - Tapping anywhere on the Card or tapping the "Email" button opens the device's native email client (Gmail, Outlook, etc.) with pre-filled `mailto:arunbaalajiabs@gmail.com?subject=Fuel%20Logger%20Support%20%26%20Feedback`.
      - Added the `<queries>` intent filter for `mailto:` to `android/app/src/main/AndroidManifest.xml` to comply with Android 11+ (API 30+) package visibility requirements.

### Completed in Version 2.14.0 (Build 18):

31. **Cloud Fuel Types & Custom Colors Persistence (`fuel_types` table) + Self-Healing Sync**:
    - [x] **Supabase Cloud Database Persistence** (`SupabaseService`):
      - Implemented full CRUD for fuel types and custom colors: `getCloudFuelTypes()`, `addCloudFuelType()`, `updateCloudFuelTypeColor()`, and `deleteCloudFuelType()` interacting directly with the Supabase `fuel_types` table scoped by `user_id`.
      - When any user adds a new fuel type, deletes a fuel type, or picks a custom color, the changes are stored permanently in the cloud database.
    - [x] **Self-Healing Fuel Types From Logs** (`GarageProvider.syncFuelTypesWithCloudAndLogs`):
      - When an existing user signs in, the engine checks their cloud `fuel_types` and their actual `fuel_logs`.
      - Any fuel types already present in their fill-up records (e.g. `XP95`, `XP100`, `Standard petrol`) are automatically populated into their active fuel types list, matching the Calculations breakdown 100%.
      - Fixes the bug where an existing user saw 3 fuel types in Calculations but only 1 in the Upload dropdown and Settings.
    - [x] **Strictly Single Default for New Users**:
      - When a brand new user signs in (0 cloud entries, 0 logs), their garage starts with strictly ONE fuel type: `Standard petrol` (with `#FF5252` accent).
      - If that user adds another fuel type or customizes a color, it is saved in the database under their `user_id`.
    - [x] **User-Scoped Local Cache** (`CacheService`):
      - Scoped cached fuel types and custom colors by `userId` (`cached_fuel_types_<userId>`, `cached_fuel_colors_<userId>`).
      - Preserves user customizations when signing in and out, preventing cross-account contamination while ensuring 0ms instant offline startup.

### Completed in Version 2.15.0 (Build 19):

32. **Backend Database Trigger Cleanup & Strict Single "Standard petrol" Default**:
    - [x] **Legacy Database Trigger Cleanup** (`GarageProvider.syncFuelTypesWithCloudAndLogs`):
      - Discovered that Supabase backend trigger `on_auth_user_created` calls `handle_new_user()`, which automatically populated new accounts with 4 legacy fuel types (`XP95`, `XP100`, `Unleaded`, `Power`).
      - Added automatic legacy trigger detection: when a user has zero fill-up logs and their cloud types match the 4 legacy trigger defaults, the client silently purges those 4 rows from the Supabase `fuel_types` table.
      - Resets their garage strictly to ONE default: `Standard petrol` (with `#FF5252` accent), matching user requirements.
    - [x] **Naming Standardization**:
      - Automatically renames any lingering `Standard / Unleaded` references from cloud database or cache into `Standard petrol`.
    - [x] **Supabase Trigger Schema Update** (`supabase_schema.sql`):
      - Updated `handle_new_user()` in SQL schema to insert only `('Standard petrol', '#FF5252')` for newly registered users.
    - [x] **Total Local Cache Isolation** (`CacheService`):
      - Removed global fallback keys (`cached_fuel_types`, `cached_fuel_colors`) when a user ID is available, ensuring zero cache crosstalk across different accounts tested on the same physical device.

### Completed in Version 2.16.0 (Build 20):

33. **Support Email Subject URI Encoding & Google Play Production Release Assets**:
    - [x] **Fixed Mailto Subject Plus Sign Bug** (`SettingsView._launchSupportEmail`):
      - Resolved issue where Dart's default `Uri(queryParameters: ...)` encoded spaces as `+`, causing email apps (like Gmail) to display `Fuel+Logger+Support+&+Feedback`.
      - Migrated to RFC 6068 standard URI percent-encoding (`%20`), formatting the subject cleanly as `Fuel Logger: Support & Feedback`.
    - [x] **Google Play Release Signing & Keystore Automation**:
      - Generated production upload keystore (`upload-keystore.jks`) using RSA 2048-bit key valid for 10,000 days.
      - Configured Gradle signing in `android/app/build.gradle.kts` with `key.properties` protection in `.gitignore`.
    - [x] **Production App Bundle (.aab)**:
      - Compiled signed Android App Bundle ready for Google Play Store upload.
    - [x] **Verified One-Tap Native Google Sign-In with Release Keystore**:
      - Registered production release keystore SHA-1 (`18:FF:D5:C5:1F:E6:4A:B7:30:D6:3A:0B:75:0C:D7:51:D9:37:C8:C6`) under Android OAuth 2.0 Client IDs in Google Cloud Console.
      - Confirmed 1-tap in-app native Google authentication without browser popups or passkey verification.

### Completed in Version 2.17.0 (Build 21):

34. **Strategic Log Privacy Disguise & Full Production AOT Code Obfuscation**:
    - [x] **Complete Log Privacy & Disguise** (`LogsView`):
      - Removed all derived calculation chips (Mileage, distance run, fuel consumed, cost/km) from each log card in Manage Logs.
      - Log cards strictly display only the user-entered raw fill-up values: Run #, Date, Fuel Cost (₹), Volume (L), User Odometer (km), and Fuel Type.
      - Prevents testers, competitors, software engineers, or BAs from reverse-engineering per-run intermediate calculations.
      - All comprehensive analytics remain aggregated and viewable in the "View Calculations" dashboard.
    - [x] **Production AOT Binary Obfuscation**:
      - Compiled release packages with `--obfuscate --split-debug-info=symbols/`.
      - Scrambles all Dart class names, functions, and internal calculation symbols into randomized identifiers inside the ARM64 `libapp.so` binary, protecting intellectual property from decompilation.

### Completed in Version 2.17.1 (Build 22):

35. **Decimal Odometer Precision & R8 DEX Optimization**:
    - [x] **Float/Decimal Odometer Support** (`FuelLog`, `TelemetrySummary`, `TelemetryEngine`, `CsvService`, `GarageProvider`, `UploadView`, `LogsView`):
      - Upgraded `fromOdometer`, `toOdometer`, and `latestOdometer` from `int` to `double` so vehicles recording fractional trip/odometer readings import and calculate accurately.
    - [x] **R8 Code Shrinking & Resource Minification** (`android/app/build.gradle.kts`, `proguard-rules.pro`):
      - Enabled `isMinifyEnabled = true` and `isShrinkResources = true` for release builds alongside Play Core / Google Sign-In keep rules to reduce bundle download size and improve DEX optimization.

### Completed in Version 2.17.2 (Build 23):

36. **Bulk CSV Upload Telemetry & Sequence Ordering Fix**:
    - [x] **Physical Sequence Ordering Over Date Tie-Breaks** (`TelemetryEngine`, `GarageProvider`, `SupabaseService`):
      - Added canonical `TelemetryEngine.sortAscending` and `TelemetryEngine.sortDescending` helpers ordering strictly by `runId` -> `fromOdometer` -> `date` -> partial/full flag -> `createdAt`, unifying ascending calculation and reverse-chronological UI display across cache load, vehicle switch, and cloud fetch.
      - Updated `SupabaseService.getFuelLogs` query order from `date DESC` to `run_id DESC, from_odometer DESC`.
      - Fixes bulk-import calculation corruption where a single out-of-order or mistyped CSV date caused subsequent runs to be skipped or linked backward to earlier odometer readings.
    - [x] **Resilient CSV Header Mapping, Date Scaling & Append Protection** (`CsvService`):
      - Prevented derived columns (`to_odometer`, `fuel_consumed`) and volume headers (`fuel_volume`, `fuel_qty`) from overwriting `from_odometer` or `fuel_type` during re-imports or custom CSV layouts, and isolated `fill_type` to `colFlag`.
      - Scoped positional fallback column reading exclusively to headerless CSVs (`!hasHeader`) so omitting optional columns (such as `date`) does not bleed adjacent values across fields.
      - Scaled blank-date fallback staggering dynamically by total CSV row count (eliminating the 30-row cap) and added `yyyy/MM/dd`, `MM/dd/yyyy`, and UTF-8 BOM handling.
      - Added `run_id` collision offset when appending CSVs numbered `1..N` onto vehicles with existing logs, and changed omitted fuel-type fallback to `'Standard petrol'`.
    - [x] **Production Release Build**:
      - Verified 0 analyzer errors/warnings (`dart analyze lib`) and passed CSV validation suite against real bulk upload datasets.
      - Built signed, obfuscated `app-prod-release.aab` (`Version - 2.17.2 (Build 23)`).

### Completed in Version 3.0.0 (Build 24 — DEV Branch `feat/v3-dev`):

37. **Milestone 1 — Guardrails, Active-Vehicle Integrity & App Version Policy (`BUG-01`, `F7`, `F8`)**:
    - [x] **Step 0 Baseline Backup**: Tagged `v2.17.2-build23`, created `backup/v2.17.2-pre-v3`, archived production keystore/symbols/AAB locally in `C:\Users\arunb\PycharmProjects\FuelLogger-Backups\v2.17.2-build23\`, and branched `feat/v3-dev`.
    - [x] **`vehicles.is_active` Atomic Switch (`BUG-01`)**: Created `supabase_migrations/001_v3_milestone1.sql` (`set_active_vehicle` RPC + partial unique index + pre-heal) and wired atomic switching + cache reconciliation in `SupabaseService` & `GarageProvider`.
    - [x] **2-Vehicle Free Tier Limit + Option B Grandfathering (`F7`)**: Added `user_entitlements` table & trigger backfill (`is_grandfathered = true` for pre-v3 accounts), `UserEntitlement` model, add-only vehicle gate in `GarageProvider`, and `VehicleLimitDialog`. *(Superseded by Unlimited Vehicles in Build 25.)*
    - [x] **2-Backward-Version & Critical App Update Check (`F8`)**: Added `app_config` table, `AppUpdateConfig`, `UpdateCheckerService` (N / N-1 / N-2 optional, <=N-3 or `is_critical` blocking), and `UpdateDialog` (includes `"Bypass (DEV Test)"` when `AppConfig.isDev == true`).

38. **Milestone 2 — Light/Dark/System Theme Engine & UI/UX Shell Overhaul (`F1`, `F2`)**:
    - [x] **Light + AMOLED Dark Theme Engine (`F2`)**: Added `ThemeProvider` with `SharedPreferences` persistence (`System` / `Light` / `Dark` SegmentedButton in `SettingsView`), and `AppSemanticColors` `ThemeExtension` tokens across all screens.
    - [x] **Persistent Bottom Navigation & Responsive Rail (`F1`)**: Replaced single-stack home navigation with `MainShell` (`Home`, `Logs`, docked `+ Log`, `Service`, `Insights` bottom bar on phones and `NavigationRail` on `>=720dp` screens).
    - [x] **Trend Charts & Tabular Numerals**: Added `fl_chart` `MileageTrendCard` on Home and Insights, standardized formatting via `Formatters` (`intl`) with `FontFeature.tabularFigures()`, haptic feedback, and unified `SettingsView` CSV export to delegate through `GarageProvider.exportFuelLogsToCsv()`.

39. **Milestone 3 — Station Name, Remark, Privacy CSV Export & Manage Logs Popup (`F3`, `F4 Option A`)**:
    - [x] **Station & Remark Storage (`F3`)**: Created `supabase_migrations/002_v3_milestone3_station_remark.sql` (`station_name`, `remark` on `fuel_logs`), updated `FuelLog`, `SupabaseService`, and `UploadView` (station suggestion chips, remark field, compact `Entry #N`, `"Save Fill-Up"`).
    - [x] **Privacy-Safe CSV Import/Export**: Extended `CsvService` to parse and export optional `station_name` and `remark` columns while keeping derived cycle columns (`to_odometer`, `distance_traveled`, `fuel_consumed`, `calculated_mileage`, `cost_per_km`) excluded from CSV exports.
    - [x] **Manage Logs Cards & Detail Modal (`F4 Option A`)**: Restored Mileage pill and Station badge on `LogsView` cards while keeping intermediate pairing calculations hidden; tapping any card opens a bottom sheet with full raw inputs + Station/Remark + Edit/Delete actions.

40. **Milestone 4 — Service & Maintenance Logs + Phase 1.5 Notifications (`F5`, `F6`)**:
    - [x] **Service & Maintenance Tracking (`F5`)**: Created `supabase_migrations/003_v3_milestone4_service_notifications.sql` (`service_logs`, `app_announcements`), `ServiceLog` & `ServiceSummary`, `SupabaseService` & `GarageProvider` offline-capable CRUD, `ServiceLogsView` (2x2 KPIs, quick `+km`/`+months` chips, detail/edit modal), and Home **Service Due Alert Banner**.
    - [x] **Local, Scheduled & Remote Notifications (`F6`)**: Configured Android `compileSdk = 37`, core library desugaring, `POST_NOTIFICATIONS` & boot receivers (`inexactAllowWhileIdle` only — no exact alarm permissions), R8 `res/raw/keep.xml` & ProGuard rules. Implemented `NotificationService`, `Workmanager` 12-hour sync (`notificationWorkmanagerCallback`), `NotificationsView` inbox, Home notification bell badge, Settings toggle card, and updated `PRIVACY_POLICY.md`.

41. **Milestone 5 — Verification & DEV Build (`3.0.0+24`)**:
    - [x] **Static Analysis & Tests**: `dart analyze lib test` passed (`No issues found!`) and `flutter test` passed (`+15: All tests passed!` across `test/milestone1_test.dart` and `test/milestone2_to_4_test.dart`).
    - [x] **DEV Release APK**: Built `build/app/outputs/flutter-apk/app-dev-release.apk` (`57.42 MB`) for real-device QA on `com.fuellogger.app.dev`.

### Completed in Version 3.1.0 (Build 25 — DEV Branch `feat/v3-dev` Milestone 6):

42. **Milestone 6 — DEV Review Changes, Navigation Reorg & Fuel Cards (`3.1.0+25`)**:
    - [x] **DEV Google Sign-In & Auth Redirects (`P1`)**: Configured `AppConfig.googleWebClientId` (`376743404421-m2qcvgn1r17rkefqdl541o7lh8q8fnrn.apps.googleusercontent.com`) in `lib/config/env_dev.dart`, removed the pending OAuth blocker dialog in `LoginView`, and routed DEV email/OAuth redirects via `com.fuellogger.app.dev://auth`.
    - [x] **Home Dashboard Polish & New Cards (`P2`)**: Reduced top padding (`4px`), reduced `VehicleBanner` shadow glow by >60% (`blurRadius: 16 -> 6`, opacity `0.32 -> 0.12`), added **Fuel Card Limit** and **Service Due** (`MetricTile` with `FittedBox` scaling) tiles, added `_LatestServiceCard`, fixed `_LatestFillCard` `'See all'` target tab (`-> 2` Logs), and guarded `AppBar` title against compact-width overflow.
    - [x] **Navigation Reorganization (`P3`)**: Reordered `MainShell` bottom bar & `NavigationRail` to `Home`, `Insights`, `+ Log`, `Logs`, `Utilities`, removing the standalone `ServiceLogsView` tab and wrapping nav items in `Expanded` to prevent narrow-phone overflow.
    - [x] **Settings & Unlimited Garage Sync Fixes (`P4`)**: Renamed `"Appearance"` to `"Theme Mode"`, removed the 2-vehicle free cap (`VehicleLimitDialog`, `UserEntitlement`), fixed `renameActiveVehicle` customization & cache persistence, and diagnosed/resolved missing DEV Postgres Data API table `GRANT`s (`403` errors) + legacy signup trigger defaults via `supabase_migrations/005_v3_fix_new_user_trigger.sql`.
    - [x] **Merged Fuel / Service Flows (`P5`, `P6`, `P7`)**: Extracted shared `ServiceFormBody`, `ServiceEditorSheet`, and `ServiceLogCard` (`lib/widgets/service_editor.dart`); added `Fuel` / `Service` `SegmentedButton` toggles on `UploadView`, `CalculationsView` (Insights), and `LogsView`. Reordered Fuel Insights tiles (`2B = Total Fuel Volume`, `4A = Best Mileage`, `4B = Lowest Mileage`) and added Maintenance Overview, `Service Spend Trend` chart, and Service Type Breakdown. Added optional Fuel Card selector on Fill-Up form & Edit Log dialog.
    - [x] **Fuel Cards & Utilities (`P8`)**: Added `FuelCard` model (`lib/models/fuel_card.dart`), `UtilitiesView` (`lib/views/utilities/utilities_view.dart`), `supabase_migrations/004_v3_fuel_cards.sql` (`fuel_cards` table, `set_primary_fuel_card` RPC, `fuel_logs.fuel_card_id` FK), monthly auto-reset (days `1–31` with short-month clamping), and automatic fill-up spend deduction/adjustment/refund in `GarageProvider`. Updated `PRIVACY_POLICY.md` for user-entered fuel card budget labels.
    - [x] **Verification & DEV Build (`3.1.0+25`)**: `dart analyze lib test` (`No issues found!`), `flutter test` (`+23: All tests passed!` including `test/milestone6_test.dart`), and built `build/app/outputs/flutter-apk/app-dev-release.apk` (`57.95 MB`).

### Completed in Version 3.2.0 (Build 26 — DEV Branch `feat/v3-dev` Milestone 7):

43. **Milestone 7 — DEV UI Polish, Consolidated Settings, Service Types & Pollution Certificate (`3.2.0+26`)**:
    - [x] **Home Page Polish (`P7.1`)**: Converted `_LatestFillCard` empty state into a compact horizontal card matching `_LatestServiceCard`, replaced both empty-state `Log` actions with solid `accentPrimary` white-text `Log` buttons, and added `MetricTile.iconColor` so **Fuel Card Limit** uses Purple (`#AB47BC` / `#8E24AA`) and **Service Due** uses Yellow (`#FFD54F` / `#F9A825`) independently of metric value colors.
    - [x] **Bottom Navigation Micro-Animations (`P7.2`)**: Added `AnimatedContainer` expanding pill highlights, `AnimatedScale` bounce, `AnimatedSwitcher` icon transitions, and `AnimatedDefaultTextStyle` to `_NavItem`, plus press-scale `AnimatedScale` feedback on the center `+ Log` action (`MainShell`).
    - [x] **Consolidated Settings & Version String (`P7.3`)**: Merged inline `Select Vehicle` switcher, `Add New Vehicle` (`Create`), and `Delete Current Vehicle` into a single **Vehicle Customization** card; arranged Settings into the exact 8-card sequence; updated `AppVersion.display` & `fullDisplay` to `"Fuel Logger - 3.2.0 (26)"`.
    - [x] **Streamlined Service Types (`P7.4`)**: Replaced the 7 static chips and redundant free-text field in `ServiceFormBody` with a `Service Type *` dropdown defaulting strictly to `'General Repair'`, backed by user-scoped `CacheService`, `public.service_types`, and a Manage dialog with Add/Delete (`>= 1` safeguard) support.
    - [x] **Short-View Top Alignment & Narrow-Screen Safety (`P7.5`)**: Replaced vertical `Center` wrappers with `SingleChildScrollView -> Align(alignment: Alignment.topCenter)` in `CalculationsView`, `HomeView`, `UploadView`, `SettingsView`, `LogsView`, `FuelCardsView`, and `PollutionCertificateView`, and wrapped card header `Text`s in `Expanded` to prevent narrow-screen RenderFlex overflows.
    - [x] **Logs Service Parity (`P7.6`)**: Removed the AppBar `+ Add` button and service KPI tiles/headers from `_ServiceLogsTabContent` in `LogsView` so Fuel and Service history tabs mirror each other cleanly.
    - [x] **Utilities 2-Option Hub & Dedicated Fuel Cards (`P7.7`)**: Turned `UtilitiesView` into a 2-option hub (**Fuel Cards** & **Pollution Certificate**) with live status pills, moved Fuel Cards to `FuelCardsView` without any top-right `+ Add` AppBar button, and linked Home's `Fuel Card Limit` tile directly to `FuelCardsView`.
    - [x] **Pollution Certificate Tracker (`P7.8` / `F10`)**: Extended `Vehicle` (`pucExpiryDate`, `pucRenewalMonths`, clamped month arithmetic, valid/expiringSoon/expired countdown helpers), `SupabaseService`, `GarageProvider`, and `NotificationService` (`AppNotificationType.pucDue` alerts & inbox routing); created `PollutionCertificateView` with `3 / 6 / 12 Months` preset chips and 1-tap `Renewed Today`; created `supabase_migrations/006_v3_service_types_puc.sql`; updated `PRIVACY_POLICY.md`.
    - [x] **Verification & DEV Build (`3.2.0+26`)**: `dart analyze lib test` (`No issues found!`), `flutter test` (`+32: All tests passed!` including `test/milestone7_test.dart`), and built `build/app/outputs/flutter-apk/app-dev-release.apk` (`58.2 MB`, `61009898 bytes`).

### Completed in Version 3.2.1 (Build 27 — DEV Branch `feat/v3-dev`):

44. **Fuel Card Limit Color Thresholds by Remaining Balance (`3.2.1+27`)**:
    - [x] **Remaining Balance Color Scale (`FuelCard.balanceStatus` & `FuelCardStatusColor`)**: Colored remaining limit values **Green** at `50%–100%` remaining (`c.mileageGreen`), **Yellow** below `50%` remaining (`c.costAmber`), and **Red** below `25%` remaining (`c.accentPrimary`) across `HomeView`, `UtilitiesView`, and `FuelCardsView`, while keeping the Purple icon badge on Home (`#AB47BC` dark / `#8E24AA` light).
    - [x] **Verification & DEV Build (`3.2.1+27`)**: `dart analyze lib test` (`No issues found!`), `flutter test` (`+34: All tests passed!`), and built `build/app/outputs/flutter-apk/app-dev-release.apk` (`58.2 MB`, `61009898 bytes`).

### Completed in Version 3.3.0 (Build 28 — DEV Branch `feat/v3-dev` Milestone 8):

45. **Milestone 8 — Global Nav, UI/UX Elevation, Insurance, Vehicle FC & Reports (`3.3.0+28`)**:
    - [x] **Back Guard & Top-Left AppBar Vehicle Switcher (`P8.1`)**: Added `PopScope` in `MainShell` returning non-Home tabs to Home and requiring double-back `"Press back again to exit"` confirmation on Home; created `VehicleAppBarTitle` (`PageTitle • Vehicle ▾`) across `Insights`, `Logs`, `Upload`, `PUC`, `Insurance`, `Vehicle FC`, and `Reports`.
    - [x] **Home Service Align & Cleaner Cards (`P8.2`)**: Formatted `Service Due` with `|` separator and removed extra `"Due at..."` subtitle; wrapped `_LatestServiceCard`'s badge in `Expanded` so `"See all"` stays flush top-right and rendered optional `serviceName`.
    - [x] **Consolidated Settings & Creative Theme Picker (`P8.3`)**: Removed Theme Mode description subtitle, replaced `SegmentedButton` with custom 3-tile visual Theme Picker (`System`, `Light`, `Dark`), removed `Manage Fuel Types`, `Inbox`, and `Data Backup & CSV Transfer` cards from Settings (6-card layout).
    - [x] **Animated `ModeToggleBar` & Form Upgrades (`P8.4`)**: Replaced stock `SegmentedButton` with shared sliding `ModeToggleBar` on `UploadView`, `CalculationsView`, and `LogsView`; replaced Fuel dropdown `'Add Custom Fuel Type...'` item with a side **Manage Fuel Types** modal button (Add / Recolor / Delete); removed Service `'Add Service Type...'` dropdown item and added optional `Service Name` field (`service_logs.service_name`).
    - [x] **Utilities 5-Card Hub (`P8.5`), Insurance (`F11`), Vehicle FC (`F12`) & Reports (`F13`)**: Expanded `UtilitiesView` to 5 hub cards; built `InsuranceView` (`VehicleInsurance`, `public.vehicle_insurances`, multi-policy CRUD + `<= 15d` reminders), `VehicleFcView` (optional `Valid From`, `Valid To`, clearable `1/2/5/15 Yr` chips + `<= 30d` reminders), and `ReportsView` + `ReportService` (moved Data Backup CSV tools + `This Month` / `Last Month` / `From – To` filtered `.csv` and `.pdf` export via pure-Dart `pdf`).
    - [x] **SQL Migration (`007`) & Verification**: Applied `supabase_migrations/007_v3_insurance_fc_service_name.sql` on DEV Supabase, updated `PRIVACY_POLICY.md`, bumped to `3.3.0+28`, verified `dart analyze lib test`, `flutter test`, and foreground DEV APK build (`app-dev-release.apk`).

### Completed in Version 3.4.0 (Build 29 — DEV Branch `feat/v3-dev` Milestones 9 & 10):

46. **Milestone 9 — Brand & Logo Rebrand (`Fuel Logger` -> `Tadren`) & Staged Sample 19A Assets (`3.4.0+29`)**:
    - [x] **Promoted Staged Sample 19A Visual Pack**: Copied `assets/`, `android/app/src/main/res/` (`mipmap-anydpi-v26` adaptive icon layers & `launch_background.xml`), and `store_assets/` (`icon_512.png`, `feature_graphic_1024x500.png`, 1024 masters).
    - [x] **Tadren Identity & Compatibility Invariants**: Updated labels (`"Tadren (DEV)"` / `"Tadren"`), version string (`"Tadren - 3.4.0 (29)"`), notifications, PDF reports (`ReportService`), User Guide, and `PRIVACY_POLICY.md` while keeping `com.fuellogger.app`/`.dev`, OAuth schemes (`fuellogger://`, `com.fuellogger.app://`, `com.fuellogger.app.dev://`), and DB/cache identifiers unchanged.

47. **Milestone 10 — Handcrafted Cockpit UI/UX Overhaul & Minimalist 1A Onboarding (`3.4.0+29`)**:
    - [x] **Cockpit Dark & Swiss Light Design System + Offline Fonts**: Configured Cockpit Dark (`#0B0B0C` / `#151517` / `1px #262629`) & Swiss Light (`#F4F4F0` / `#FFFFFF` / `1px #DCDCD8`) with `#E63946` / `#D62839` Racing Red, bundled `SpaceGrotesk` & `JetBrainsMono` `.ttf` fonts cleanly offline, and migrated all icons across screens/widgets to `phosphoricons_flutter`.
    - [x] **Minimalist 1A Onboarding (`LoginView`)**: Track diagonal curve & subtle `TAD/REN` watermark backdrop canvas, Sample 19A mark + `"Every run leaves a mark."`, zero copy blurbs or version footer on welcome stage, cream Google & Email CTAs (Email Sign-In / Sign-Up / Forgot Password in bottom sheet), dark hairline `"Continue as Guest (Offline)"`, and crimson `"Create account"`.
    - [x] **Core Cockpit Overhaul (`MainShell`, `HomeView`, `UploadView`, `LogsView`, `CalculationsView`, `UtilitiesView`, `SettingsView`)**: Modal sheet `+ Log` workflow on `MainShell` hosting one-handed `UploadView` with thumb-zone custom keypad + `System`/`Cockpit` keyboard toggle and collapsible `Optional:` drawer; borderless hero mileage + sparkline & 2x2 instrument grid on `HomeView`; `All | Fuel | Service` vertical timeline rail + `[PDF]` AppBar trigger on `LogsView`; divided hairline spec grids on `CalculationsView`; Matte primary card wallet gauge + 5-row Glovebox Bay on `UtilitiesView`; `Cockpit | Swiss Light | System` visual picker on `SettingsView`.
    ### Completed in Version 3.4.3 (Build 32 — DEV Branch `feat/v3-dev` Milestone 10.3):
48. **Milestone 10.3 — Pure OLED Obsidian Borderless (`A2 Darker`), User Profiles, Keyboard HUD, Marks Fix & Card Symmetry (`3.4.3+32`)**:
- [x] **DEV SQL `011_v3_user_profiles_avatars.sql`**: Created `public.user_profiles` with per-user `(select auth.uid())` RLS policies + minimal `authenticated` GRANTs, public `avatars` Storage bucket (`<=512KB`, user-folder RLS), and updated DEV `app_config` to `3.4.3` build `32`.
- [x] **Obsidian Borderless Theme & Signal Red Lock**: Upgraded dark palette to `#000000` canvas, borderless `#0E0E12` surface cards (`cardBorder = Colors.transparent`, `#1B1B22` reserved for internal hairlines/inputs), `#17171D` elevated panels, `#050507` bottom bar, Signal Red `#E63946` across `colorScheme.secondary`, `ChoiceChip`, & CSV reports, while keeping Swiss Light crisp (`#DCDCD8` 1px borders).
- [x] **Home, Marks & Account/Settings**: Swapped Home gear for circular `UserAvatarWidget`, removed selected pill caret/picker, set `26dp` graph gap, renamed `Logs` -> `Marks` (`68dp` minHeight bar), fixed `Service -> Fuel` filter snap-back bug, removed `PDF` AppBar icon, unified `_FuelTimelineCard` & `ServiceLogCard` (`c.cardBoxBorder`, fuel dot + fuelType always visible, grey mileage), added Profile Editor sheet (`Display Name` + compressed `<=256x256` JPEG avatar + `Reset to Default`), and consolidated `About Tadren` modal (`User Guide` & `Developer Support`).
- [x] **Fill-Up / Service Keyboard HUD & UI Symmetry Pass**: Created `KeyboardInputHud` pinned directly above system keyboard in both Fuel & Service forms, removed modal `×` close button, widened `Fuel | Service` (`36dp`), balanced full-width Row 2 (`36dp`), unified heights via `IntrinsicHeight` & uniform `minHeight` across Home, Insights, Utilities (`60dp` rows), Reports, and Settings (`58dp` rows).
- [x] **Verification (`3.4.3+32`)**: Added `test/milestone10_3_obsidian_test.dart`, verified `dart analyze lib test` (`No issues found!`), `flutter test` (`68/68` passing), Dark Obsidian & Swiss Light visual screenshot audits, and DEV release APK build.

    ### Completed in Version 3.4.4 (Build 33 — DEV Branch `feat/v3-dev` Milestone 10.4):
49. **Milestone 10.4 — Creative Signal-Red Tachometer Pull-to-Refresh (`R1` • `3.4.4+33`)**:
- [x] **Pure-Flutter `TadrenRefreshIndicator` (`lib/widgets/tadren_refresh_indicator.dart`)**: Implemented zero-dependency `NotificationListener<ScrollNotification>` + `CustomPainter` (`_TachometerRefreshPainter`) with a `250°` motorsport arc (`145° -> 395°`), 9 graduated ticks (`>70%` redline accent), Signal Red (`#E63946` Dark / `#D62839` Light) lock independent of vehicle color, `4dp` Signal Red pivot, `PULL RPM -> RELEASE -> SYNCING` redline pulse, `HapticFeedback.mediumImpact()` one-shot trigger, Android `ClampingScrollPhysics` + `BouncingScrollPhysics` support, top stretch-glow suppression, nested horizontal scroll isolation (`depth == 0 && axis == Axis.vertical`), `disableAnimations` fallback, and `220ms` `Curves.easeOutCubic` collapse.
- [x] **Full 8-Screen Integration & Version Gate (`3.4.4+33`)**: Replaced stock `RefreshIndicator` across `home_view.dart`, `calculations_view.dart`, `logs_view.dart`, `utilities_view.dart`, `fuel_cards_view.dart`, `insurance_view.dart`, `pollution_certificate_view.dart`, and `vehicle_fc_view.dart`; bumped `version.dart` + `pubspec.yaml` to `3.4.4+33`; ran DEV SQL `supabase_migrations/012_v3_tadren_app_config_3_4_4.sql` on DEV Supabase (`qjwuajdcyrdlnjplvtsr`).
- [x] **Verification (`3.4.4+33`)**: Added `test/milestone10_4_refresh_test.dart`, verified `dart analyze lib test`, `flutter test`, Dark Obsidian & Swiss Light `R1` preview renders, and DEV release APK build.

    ### Completed in Version 3.4.5 (Build 34 — DEV Branch `feat/v3-dev` Milestone 10.5):
50. **Milestone 10.5 — Floating Capsule Nav, Retired Type Persistence, Date/PUC/Contrast Fixes, Driving Licence & Firebase Telemetry (`3.4.5+34`)**:
- [x] **BUG-02 — Retired Fuel & Service Type Persistence**: Updated `GarageProvider.syncFuelTypesWithCloudAndLogs` & `syncServiceTypesWithCloudAndLogs` with pending-delete queueing (`CacheService`) and first-time-only log seeding so deleted fuel/service types never resurrect on refresh while historical `Marks` & `Insights` records stay intact; preserved retired `log.fuelType` inside `LogsView._showEditDialog`; added confirmation prompts on types with history in `ManageFuelTypesDialog` & `ServiceFormBody`; stopped `SupabaseService.updateCloudFuelTypeColor` from re-inserting retired grades into `fuel_types`.
- [x] **UI-01 — Floating Capsule Bottom Navigation Bar (`lib/views/shell/main_shell.dart`)**: Replaced docked bar with detached `64dp` capsule (`#18191E` Dark / `#FFFFFF` Light, `borderRadius: 34`), `Scaffold(extendBody: true)`, Signal Red active tabs without oval boxes, Signal Red `+ Log` CTA, and `100dp + viewPadding.bottom` scroll clearance across `HomeView`, `CalculationsView`, `LogsView`, and `UtilitiesView`.
- [x] **BUG-03, UI-02 & UI-03 (`compact_date_field.dart`, `pollution_certificate_view.dart`, `app_theme.dart`)**: Added `CompactDateField` + `ResponsiveTwoFieldRow` to prevent `"YYYY-MM-DD"` two-column clipping on `360dp` screens across `InsuranceView`, `ServiceFormBody`, and `DrivingLicenceView`; updated PUC AppBar title (`'PUC Certificate'`) & label (`'PUC Expiry Date'`); improved Swiss Light contrast (`costAmber` `#8A5200`, `textMuted` `#6B6B70`) and dedicated `inputBorder` (`#85857F` Light / `#6A6A76` Dark).
- [x] **FEAT-01 & DEV SQL `013_v3_driving_licences.sql`**: Created user-scoped `DrivingLicence` model, `CacheService`/`SupabaseService`/`GarageProvider` CRUD + `30`-day expiry alerts (`NotificationService`), `DrivingLicenceView`, and Utilities `Driving Licence` row; executed `013_v3_driving_licences.sql` and verified `011` (`user_profiles`/`avatars`) + `app_config` (`3.4.5+34`) on DEV Supabase (`qjwuajdcyrdlnjplvtsr`).
- [x] **TELEM-01 — Firebase Crashlytics & Analytics (`lib/services/telemetry_service.dart`)**: Added `firebase_core`, `firebase_crashlytics`, `firebase_analytics`, Gradle plugins (`google-services:4.6.0`, `crashlytics:3.0.8`), isolated DEV/PROD `google-services.json`, fatal crash handlers + privacy-safe feature events, and updated `PRIVACY_POLICY.md`.
- [x] **Verification (`3.4.5+34`)**: Added `test/milestone10_5_test.dart`, verified `dart analyze lib test` (`No issues found!`), `flutter test` (`79/79` passing), and DEV release APK build (`build\app\outputs\flutter-apk\app-dev-release.apk`).

---

    ### Completed in Version 3.6.1 (Build 40 — `feat/v3-dev` DEV ONLY • Milestone 15):
    - **UI-15.1 (Modern `TadrenDropdownField` & Bottom Sheets)**: Created `lib/widgets/tadren_dropdown_field.dart` (`TadrenDropdownField<T>` + `showTadrenSelectSheet<T>`) and replaced all 6 classic dropdowns across `settings_view.dart`, `logs_view.dart`, `fuel_cards_view.dart`, `service_editor.dart`, and `upload_view.dart`.
    - **FEAT-15.1 (25-Day Fill-Up Nudge)**: Raised `NotificationPreferences.fillUpNudgeDays` default from `14` to `25` with a one-time `CacheService` migration and dynamic Settings subtitle.
    - **FIX-15.1 (Home / Notification -> Fuel Insights Tab Sync)**: Added `CalculationsView.modeNotifier` and `MainShell._openInsightsTab` so Home `Distance`, hero chart, `Fuel Spend`, and `'insights'` notification payloads open `Insights -> Fuel`.
    - **UI-15.2 / UI-15.3 / UI-15.4**: Restored `22dp` pill capsules on `+ Log -> Fuel`, standardized `CompactDateField(useStandardFieldStyle: true)` in Trip Start/Edit, and replaced `Month Spend` with all-time `Fuel Spend` on Home.
    - **SEC-15.1 (Full Security Lock-Down & SQL `019`)**: Added `SecureStorageService` (`flutter_secure_storage: ^11.2.0`), `android:allowBackup="false"` + backup XML rules, full `clearUserCache` on sign-out, CSV formula-injection guard, SQL `019` private `avatars` bucket + 24h signed URLs, neutral sign-up errors, `FLAG_SECURE` scoped to `DrivingLicenceView`, `android:host="auth"` deep links + `src/dev/AndroidManifest.xml`, SHA-pinned CI workflows, `prodRelease` `key.properties` Gradle guard, and PII-safe `service_logged` analytics.
    - **Verification**: `dart analyze lib test` (`No issues found!`) and `flutter test` (`132/132` passed).

    ### Completed in Version 3.6.0 (Build 39 — `feat/v3-dev` DEV ONLY • Milestone 14 Stage 1):
54. **Milestone 14 (Stage 1 DEV) — Simple UI Redesign & Play PROD Automation Prep (`3.6.0+39`)**:
- [x] **UI-14.1 & UI-14.2 — Settings `Vehicles & Garage` Sheet & Personal/Commercial Gating (`settings_view.dart`, `vehicle.dart`, `garage_provider.dart`, `supabase_service.dart`, `utilities_view.dart`)**: Removed divider between theme tiles and `Black Mode`; moved vehicle management into compact `Vehicles & Garage` sheet (`_ManageVehiclesModalSheet`) with per-vehicle `Commercial Vehicle` switch (`is_commercial`); gated `Road Tax (Commercial)` and `Permits (Commercial)` in `UtilitiesView` behind `showCommercialDocs`.
- [x] **UI-14.3, UI-14.4, UI-14.5 & UI-14.6 — Simpler Log, Home, Insights & `History` (`upload_view.dart`, `home_view.dart`, `calculations_view.dart`, `main_shell.dart`, `logs_view.dart`, `user_guide_sheet.dart`)**: Auto-hid single-grade fuel chips in `+ Log → Fuel` and moved `Manage Grades ›` into `More Details`; moved Home vehicle switcher into AppBar (`_AppBarVehiclePill`) and merged Fuel/Service cards into `_RecentActivityCard`; trimmed `OVERALL TELEMETRY` to 6 essential cells and hid single-grade comparison/breakdown in `Insights`; renamed `'Marks'` → `'History'`.
- [x] **REL-14.1 & DEV SQL `018` (`play_prod_release.yml`, `whatsnew-en-US`, `018_v3_m14_vehicle_commercial_config.sql`, `test/milestone14_test.dart`)**: Added approval-gated GitHub Actions Play PROD release workflow + `whatsnew-en-US` release notes; applied `018` to DEV Supabase (`qjwuajdcyrdlnjplvtsr`) only; passed `dart analyze lib test` + `126/126` `flutter test` cases, and built DEV APK (`3.6.0+39`). *(Stage 2 PROD cutover held for DEV QA approval.)*

    ### Completed in Version 3.5.3 (Build 38 — `feat/v3-dev` DEV ONLY • Milestone 13.1):
53. **Milestone 13.1 — Fuel Switch Contrast, Black Mode Copy, Trip Split Cleanup & `1.3×` Polish (`3.5.3+38` — DEV ONLY)**:
- [x] **FIX-13.1.1 — Fuel Card `Allow Over-Limit` Switch Contrast (`fuel_cards_view.dart`)**: Replaced `activeColor: c.accentPrimary` with `activeThumbColor: Colors.white`, `activeTrackColor: c.accentPrimary`, and `MaterialTapTargetSize.padded` (`48dp`) across Light, Dark, and Black modes.
- [x] **UX-13.1.1 — Clean Black Mode Row (`settings_view.dart`)**: Removed `'Pure #000000 OLED black surfaces'` subtitle under `'Black Mode'` while preserving `50dp` row height and Light-mode tooltip.
- [x] **FIX-13.1.2 & UX-13.1.2 — Trip Split Sheet & Dock Cleanup (`trips_upload_body.dart`, `trip_cost_calculator.dart`)**: Conditionally hid empty `Used Fuel` / `Service` rows in `Select Items`, defaulted `_includeService` to `false` when no service items exist, guarded `effectiveUsedFuelCost > 0` / `serviceCost > 0` in `TripCostCalculator`, and removed `Split` from `TripAddActionsGrid` (`Stop | Fuel | Service | Expense` only, keeping `_TripSplitSection` inside `TripDetailSheet`).
- [x] **UX-13.1.3 — `1.3×` Ellipsis & User Guide Refresh (`user_guide_sheet.dart`, `metric_tile.dart`, `utilities_view.dart`, `reports_view.dart`)**: Updated User Guide (`Light, Dark, Black Mode & Tachometer PTR`, `Trip Date`, `Equal Cost Split`), wrapped `MetricTile` subtitle & `'PRIMARY FUEL CARD'` header in `FittedBox(scaleDown)`, and set `minHeight: 48` + `FittedBox` on `ReportsView` format chips.
- [x] **DEV SQL `017`, Tests & DEV APK Gate (`3.5.3+38`)**: Applied `017_v3_tadren_app_config_3_5_3.sql` on DEV Supabase (`qjwuajdcyrdlnjplvtsr`), added `test/milestone13_1_test.dart`, passed `dart analyze lib test` + `122/122` `flutter test` cases, and built DEV APK.

    ### Completed in Version 3.5.2 (Build 37 — `feat/v3-dev` DEV ONLY • Milestone 13):
52. **Milestone 13 — UX Simplification, Theme Modes, Trips Split, Notification Fixes & Fuel Edit/Insights Polish (`3.5.2+37` — DEV ONLY)**:
- [x] **FIX-13.1 — Notification Dedupe & Zone-Safe Lock (`notification_service.dart`, `garage_provider.dart`)**: Added zone-safe `_withEvalLock` queue + synchronous `_sessionShownKeys` deduplication across all 7 `evaluate*` methods; `GarageProvider.switchVehicle` passes `allowImmediateOsAlerts: false` so vehicle switching never repeats immediate OS chimes/banners.
- [x] **FEAT-13.1 — `'Standard / Unleaded'` & Fuel Grade Rename (`fuel_type_manager_dialog.dart`, `garage_provider.dart`, `supabase_service.dart`, `cache_service.dart`, `fuel_log.dart`, `016_v3_m13_trips_split_fuel_rename.sql`)**: Restored `'Standard / Unleaded'` default fuel name, added reverse alias color fallback, and added pencil rename button (`ManageFuelTypesDialog`) cascading atomically across `fuel_types`, `fuel_logs`, and local cache while keeping custom hex colors.
- [x] **UX-13.1 — `Light` / `Dark` / `System` + `Black Mode` (`app_theme.dart`, `theme_provider.dart`, `app.dart`, `settings_view.dart`)**: Renamed theme tiles to `Light | Dark | System`, updated `Dark` to Soft Dark Slate (`#121318`), and added persistent `Black Mode` (`#000000` OLED) switch beneath the theme selector.
- [x] **FEAT-13.2 & FIX-13.2 — Trip Cost Split, Auto Return Stop, Trip Date & 48dp Switch (`trip.dart`, `trip_item.dart`, `trip_cost_calculator.dart`, `trips_upload_body.dart`, `trip_detail_sheet.dart`)**: Added equal split (`whole` / `selected` items, `2–99` people, `Split Total` / `Per Person Share` / `Your Unsplit Cost`, Copy Split Summary, split pills), auto closing `<Start Location>` return stop (`END • <Point A>`), `Trip Date` picker in Start/Edit Trip, and `48dp` high-contrast Round Trip toggle.
- [x] **UX-13.2 & Post-QA Requests (`home_view.dart`, `utilities_view.dart`, `logs_view.dart`, `calculations_view.dart`, `mode_toggle_bar.dart`)**: Fixed Home over-limit negative Card Balance (`Formatters.signedCurrency` + Signal Red `OVER LIMIT`), plain labels (`Distance`, `Card Balance`, `Documents`), 2-card Utilities (`VEHICLE & FUEL` / `COMMERCIAL & REPORTS`), `44dp+` hit targets, calm `Marks` cards, 1-strip Trips `+ Add` dock, Signal Red border on `OVERALL TELEMETRY` in Fuel Insights, and `Full Tank` / `Partial Fill` toggle in Fuel Edit dialog (`fuel_fill_flag`).

    ### Completed in Version 3.5.1 (Build 36 — `feat/v3-dev` & `main` Synced • Milestone 12 PROD Cutover):
51. **Milestone 12 — Production Cutover, UX Review Batch, Guest Removal, PROD Key Isolation & Store Media (`3.5.1+36`)**:
- [x] **UX-12.1 — Utilities `# days Left` & Lowest Insurance Days (`utilities_view.dart`, `insurance_view.dart`)**: Replaced `'d OK'` / `'d SOON'` with `'$d day(s) Left'` (`TODAY` on `0d`, `EXP` when expired); fixed `UtilitiesView._insuranceBadge` to pick the lowest non-expired remaining days across all policies (`<=15d` amber even alongside longer renewals); added `_InsuranceStatusBanner` and soonest-first sorting in `InsuranceView`.
- [x] **UX-12.2 — Fuel Cards Over-Limit Toggle & Negative Balance (`015_v3_fuel_cards_overlimit.sql`, `fuel_card.dart`, `formatters.dart`, `fuel_cards_view.dart`, `utilities_view.dart`, `upload_view.dart`, `garage_provider.dart`)**: Added `allow_overlimit` flag, `Formatters.signedCurrency` (`-₹450`), `Allow Over-Limit` switches on `_FuelCardItem` and `_FuelCardEditorSheet` (with `isExpanded: true` on reset-day dropdown), `'OVER LIMIT'` Signal Red badges, unclamped negative `remaining` when enabled vs hard block (`wouldExceedFuelCardLimit`) when disabled.
- [x] **UX-12.3 & UX-12.4 — Multi-Category Reports & User Guide (`reports_view.dart`, `report_service.dart`, `csv_service.dart`, `user_guide_sheet.dart`)**: Upgraded `ReportsView` to multi-select `FilterChip`s (`Fuel`, `Service`, `Trips`) with last-chip guard + live counts; added `ReportService.filterTrips`, `CsvService.exportTripsToCsv` RFC-4180 escaping, `exportMultiCategoryReportCsv`, and `pw.MultiPage` Trips PDF summary + table; updated `UserGuideSheet` across all 7 v3.5 sections.
- [x] **PROD-01, PROD-02 & MEDIA-01 (`login_view.dart`, `auth_provider.dart`, `env_prod.dart`, `store_assets/`)**: Strictly hid `'Continue as Guest (Offline)'` and blocked `AuthProvider.continueAsGuest()` when `!AppConfig.isDev`; verified isolated PROD keys (`hjprefmnofrqyjocihto`, Web Client `376743404421-kuj7117qutn4svh9lff4o3i97tom44br...`, `tadren-prod` `com.fuellogger.app`); regenerated `01_home.png`–`06_login.png` (guest CTA removed) and Login-themed `feature_graphic_1024x500.png`.
- [x] **PROD-03 Verification, Backup, Archive & Release Cutover (`3.5.1+36`)**: Exported pre-cutover PROD backup (`FuelLogger-Backups\pre_v3_5_1_prod\prod_backup_hjprefmnofrqyjocihto.json`), applied `001`–`015` to PROD (`min_supported_build = 24`), passed `dart analyze lib test` (`No issues found!`) + `106/106` `flutter test` cases (`test/milestone12_test.dart` + full suite), built DEV APK + signed obfuscated PROD `.aab` (`FuelLogger-Backups\v3.5.1-build36\`), merged `feat/v3-dev` -> `main`, and tagged `v3.5.1-build36`.

Test results:
1. Vehicle & garage - change vehicle selection drop style. It's looks classic. Need a modern drop down style. Also change drop down style all over the app. 
2. Change fuel fill reminder to 25 days instead of 14 days. 
3. Home page - if I click distance, it's open insights but it's not redirect to fuel. It's stays on where user clicked catagory like trip. 
4. Log page - Fuel - change shape for full/partial fill, fuel card, date and fuel setting shapes. 
5. Log page - Trip - Match odo and trip date input field shape. It's look different.
6. Home page - Change month spend with any other important.
7. check Ui test results.md and Vulnerability test result.md plan for next dev build.








