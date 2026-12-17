# Fuel Logger (Rebranding Post-Publish → Tadren) — Master Product & Engineering Plannings

> **Status:** Milestones 1–12 Built & Signed Bundle Archived (`Tadren 3.5.1+36` • `main` Synced • PROD & DEV SQL `001`–`015`) + Milestones 13–15 Implemented on DEV (`3.6.1+40` • `feat/v3-dev` • DEV SQL `016`–`019`).  
> **Active Repository:** `C:\Users\arunb\PycharmProjects\FuelLogger-Flutter` (`https://github.com/Arunb001/FuelLogger-Flutter.git`)  
> **Current Production Release Candidate:** `Version - 3.5.1 (Build 36)` (`main` tagged `v3.5.1-build36` • PROD holds until DEV Milestone 15 UI & Security QA passes)  
> **Historical Changelog:** [`instructions.md`](instructions.md)

---

## 1. Mandatory Developer Rules & Antigravity Skills (For Development Chats)

> **CRITICAL:** Every development chat working on `FuelLogger-Flutter` MUST follow these rules without exception.

### 1.1 Development & Build Workflow Rules
1. **Take Last Production Backup Before Any DEV Changes / Development Starts (Mandatory First Gate):**
   - Before making **any** DEV code changes or starting feature development, complete the full last-production backup in Section 2.2 first:
     - Freeze & push Git tag `v2.17.2-build23` + branch `backup/v2.17.2-pre-v3` at current production commit `4f3eedd`.
     - Archive all gitignored last-production outputs & signing secrets locally (`build/app/outputs/bundle/prodRelease/app-prod-release.aab`, `build/app/outputs/flutter-apk/app-prod-release.apk`, `build/app/outputs/mapping/prodRelease/mapping.txt`, `symbols/`, `android/upload-keystore.jks`, `android/key.properties`) — **never commit signing keys to GitHub**.
     - Export current **PROD** (`hjprefmnofrqyjocihto.supabase.co`) and **DEV** (`qjwuajdcyrdlnjplvtsr.supabase.co`) Supabase schemas & data snapshots.
   - Only **after** the last production backup is verified complete may development begin on an isolated feature branch (e.g., `feat/v3-dev`).
2. **Two-Track Branching, DEV-Only Builds & Production Hotfix Isolation:**
   - **Track A — Current Production Hotfixes ONLY (`main` / `v2.17.2+23`):**
     - `feat/v3-dev` has diverged significantly from `main` (v3 UI/nav redesign, Fuel Cards, Service Logs, new DB tables/RPCs) and remains under active DEV development & QA. **NEVER** ship or cherry-pick unapproved `feat/v3-dev` changes to Production to fix a current Closed Testing / Production bug.
     - If Closed Testing or Production users report any issue:
       1. Cut a dedicated hotfix branch directly from `main` (currently `4f3eedd`, tagged `v2.17.2-build23`), e.g., `hotfix/v2.17.3`.
       2. Keep the fix strictly scoped to the `v2.17.x` Dart/Android layer and compatible with the **existing PROD Supabase schema** — do **NOT** depend on `supabase_migrations/001..005`.
       3. **Play Store `versionCode` Collision Guard:** Increment `AppVersion.buildNumber` sequentially from the last uploaded PROD `.aab` (`23 -> 24 -> 25...`). Before `feat/v3-dev` later releases to PROD, verify `v3`'s `buildNumber` is **strictly higher (`>`)** than the highest PROD hotfix `buildNumber`.
       4. Run tests (`dart analyze lib`, `flutter test`), and build/upload a PROD `.aab` **ONLY when explicitly told** *"proceed with production hotfix"* (or *"proceed with production"*).
       5. Merge the released hotfix into `main`, create a new tag (`v2.17.x-buildN`), archive `.aab` + `mapping.txt` + `symbols/` into `FuelLogger-Backups\v2.17.x-buildN\`, and port the bugfix forward to `feat/v3-dev` if still applicable.
   - **Track B — Active DEV Feature Track (`feat/v3-dev`):**
     - Always build and test **DEV flavor only**:
       ```bash
       flutter build apk --flavor dev -t lib/main_dev.dart --release
       ```
     - DEV connects strictly to DEV Supabase (`https://qjwuajdcyrdlnjplvtsr.supabase.co`, package `com.fuellogger.app.dev`, name `"Fuel Logger (DEV)"`).
     - **NEVER** build PROD (`--flavor prod`, `com.fuellogger.app`, `https://hjprefmnofrqyjocihto.supabase.co`) or compile `.aab` bundles from `feat/v3-dev` unless explicitly told *"proceed with production"*.
3. **Always Maintain SemVer + Build Number (`Fuel Logger - #.#.# (#)`):**
   - Every code iteration, bugfix, or feature build **MUST** increment and synchronize [`lib/config/version.dart`](lib/config/version.dart) (`appVersion`, `buildNumber`) and [`pubspec.yaml`](pubspec.yaml) (`version: X.Y.Z+N`) before building or pushing (respecting the Track A vs. Track B `versionCode` guard in Rule #2). UI footer strings use `AppVersion.display` formatted as `"Fuel Logger - #.#.# (#)"` (updated from `"Version - #.#.# (Build #)"` in M7; once post-publish **Milestone 9 / Change #1** is executed, this updates to `"Tadren - #.#.# (#)"` and `"Tadren (DEV)"` / `"Tadren"` while preserving `com.fuellogger.app.dev` / `com.fuellogger.app`).
4. **Test Everything First $\rightarrow$ Synchronous Foreground Build $\rightarrow$ GitHub Push:**
   - **Step A (Verify First):** Run `dart analyze lib`, unit tests (`flutter test`), and check all affected flows (Light/Dark/System themes, offline cache, Supabase sync) **before** starting an APK build.
   - **Step B (Foreground Build Monitoring):** Never leave an APK/AAB build running unmonitored in the background. Wait and check build progress until compilation completes and confirm success before finishing your turn.
   - **Step C (Docs & GitHub Push):** Update [`instructions.md`](instructions.md) (changelog & release summary) and check off completed items in this `Plannings.md`, then commit with a clear message and push to `origin` on GitHub.
   - **Step D (Notify User):** Report test results, exact build output path/size, and commit hash only after everything succeeds.
5. **Backward-Compatible SQL Migrations & Mandatory DEV Execution Before QA Handoff:**
   - Save every SQL change as an idempotent migration script under `supabase_migrations/` (using `IF NOT EXISTS` / `ADD COLUMN IF NOT EXISTS`).
   - **Mandatory Post-Dev DEV SQL Step:** Right after finishing feature development (before building the final DEV APK or handing off to user / OpenCode testing), the **DEV chat MUST run & verify the new migration against DEV Supabase ONLY** (`qjwuajdcyrdlnjplvtsr.supabase.co` via `supabase_mcp` — and verify dependent earlier DEV migrations like `011_v3_user_profiles_avatars.sql` are active cleanly), confirm tables/RLS/policies/`app_config` succeeded, and explicitly state SQL verification in its final handoff summary. **NEVER apply migrations to PROD (`hjprefmnofrqyjocihto`).**
6. **Dual-Gate v3 Production Release Policy:**
   - `feat/v3-dev` (`v3.x`) **MUST NOT** be merged into `main` or released to Google Play Production until **BOTH** gates pass **and** the user gives explicit release approval:
     - **Gate 1 (Google Play Gate):** Google Play approves Production access for `com.fuellogger.app` (Closed Testing window target `~Dec 8, 2026+`).
     - **Gate 2 (Complete DEV QA Gate):** All planned v3 features are 100% implemented, all DEV SQL migrations (`001`–`005`+) are tested, and the user signs off after real-device DEV APK QA.
   - **Pre-PROD Cutover Checklist:** Right before releasing `v3.x` to PROD, take a fresh PROD Supabase backup, confirm `AppVersion.buildNumber > latest PROD hotfix buildNumber`, and apply `supabase_migrations/` idempotently on PROD Supabase.
7. **Explicit Track Confirmation Rule (For Development Chats):**
   - Every task/bug report sent to a development chat targets either **`[DEV: feat/v3-dev]`** or **`[PROD HOTFIX: hotfix/v2.17.x from main]`**. If the target track is ambiguous, confirm with the user before editing any files.

### 1.2 Installed & Recommended Antigravity Skills / Plugins
- **Dart and Flutter** (`antigravity-plugins-official/plugin/flutter` — *Installed*):
  - Use skills `flutter-apply-architecture-best-practices`, `flutter-build-responsive-layout`, `flutter-fix-layout-issues`, `dart-run-static-analysis`, `dart-add-unit-test`, `flutter-add-widget-test`, plus `flutter_dart-mcp-server` tools.
- **Mobbin** (`antigravity-plugins-partners/plugin/mobbin` — *Installed*):
  - Read `best-practices` first, then use `search` + `redesign-screen` + `plain-writing` when redesigning Fuel Logger screens so the UI feels human-crafted rather than AI-templated.
- **Built-in Skills**:
  - `permissioned-github` (safe GitHub operations), `run-workflow`, `research`.
- **Optional Future Plugin**:
  - `antigravity-plugins-partners/plugin/supabase` (if direct Supabase MCP / Postgres best-practice checks are desired later).

---

## 2. Step 0: Pre-Development Backup & Environment Baseline

### 2.1 Dual-Environment Map
| Environment | Package ID | App Name | Supabase URL | Current Role |
| :--- | :--- | :--- | :--- | :--- |
| **DEV** | `com.fuellogger.app.dev` | `Fuel Logger (DEV)` | `https://qjwuajdcyrdlnjplvtsr.supabase.co` | **Active target for all v3 development & testing** |
| **PROD** | `com.fuellogger.app` | `Fuel Logger` | `https://hjprefmnofrqyjocihto.supabase.co` | Frozen at `v2.17.2+23` Closed Testing until Dec 8+ |

### 2.2 Step 0: Last Production Backup Checklist (Execute Before Any DEV Changes Start) `[DONE — 2026-11-26]`
Because [`.gitignore`](.gitignore) excludes `*.jks`, `*.keystore`, `key.properties`, `symbols/`, and `build/`, git alone does **not** back up signing secrets or compiled Play Store bundles:
- [x] **1. Git Tag & Freeze Branch:** Annotated tag `v2.17.2-build23` and branch `backup/v2.17.2-pre-v3` created at production commit `4f3eedd`, pushed to `origin`.
- [x] **2. Offline Archive of Last Production Release & Secrets:** `android/upload-keystore.jks`, `android/key.properties`, `symbols/`, `app-prod-release.aab`, `app-prod-release.apk`, `mapping.txt`, and project docs archived locally in `C:\Users\arunb\PycharmProjects\FuelLogger-Backups\v2.17.2-build23\`.
- [x] **3. Supabase Schema & Data Export:** PROD (`prod_v2_17_2_backup.sql`, `.json`, `.csv`) and pre-v3 DEV (`dev_pre_v3_backup.sql`, `.json`, `.csv`) exported on `2026-11-26` into `FuelLogger-Backups\v2.17.2-build23\supabase\`. *(Take a fresh PROD snapshot again right before executing v3 migrations on PROD.)*
- [x] **4. Feature Branch Isolation:** Created `feat/v3-dev` from the frozen `v2.17.2` baseline while keeping `main` untouched at `4f3eedd` for any isolated `hotfix/v2.17.x` PROD fixes.

---

## 3. Priority Bug Fix

### BUG-01: `vehicles.is_active` Column Always `FALSE` on Newly Created Vehicles `[APPROVED]`
- **Observed Symptom:** In Supabase `public.vehicles`, `is_active` is `TRUE` only for the signup-created `'My Vehicle'` (and stays `TRUE` if renamed). Any newly created vehicle inserts `is_active = FALSE` and never flips to `TRUE` when active/switched.
- **Verified Root Cause:**
  1. `handle_new_user()` SQL trigger inserts `'My Vehicle'` with `is_active = true`.
  2. [`SupabaseService.addVehicle`](lib/services/supabase_service.dart#L168-L172) hardcodes `'is_active': false`.
  3. [`GarageProvider.switchVehicle`](lib/providers/garage_provider.dart#L130-L149) only saves the active vehicle name locally via `CacheService.setActiveVehicle(v.name)` and never updates Supabase.
  4. [`GarageProvider.loadGarage`](lib/providers/garage_provider.dart#L104-L108) ignores `v.isActive` from DB, and [`deleteVehicle`](lib/providers/garage_provider.dart#L249-L263) does not promote the remaining vehicle in Supabase.
- **Solution Design:**
  1. **SQL Migration (`set_active_vehicle` RPC + Partial Unique Index):**
     - Add `CREATE UNIQUE INDEX IF NOT EXISTS idx_one_active_vehicle_per_user ON public.vehicles(user_id) WHERE is_active = true;`.
     - Create `public.set_active_vehicle(p_vehicle_id UUID)` (`SECURITY INVOKER` or `auth.uid()` check) that atomically sets `is_active = (id = p_vehicle_id)` for all vehicles belonging to `auth.uid()`.
  2. **Dart Client Sync:**
     - Add `SupabaseService.setActiveVehicle(String vehicleId)` calling the RPC (with graceful offline handling).
     - Call it inside `GarageProvider.switchVehicle()`, after `addVehicle()` (since `addVehicle` switches to the newly created vehicle), and inside `deleteVehicle()` when promoting the fallback active vehicle.
     - In `loadGarage()`, resolve active vehicle priority: local cache match $\rightarrow$ DB row where `isActive == true` $\rightarrow$ `vehicles.first` (and sync DB if needed).
- **Pros & Cons:**
  - *Atomic RPC + Partial Index (Chosen):* **Pros:** Zero race conditions; impossible to have 2 active rows or 0 active rows; single HTTP call; syncs across devices. **Cons:** Requires deploying 1 SQL migration to DEV (and later PROD).
  - *Client-side two-step PATCH:* **Pros:** No SQL migration. **Cons:** Network drop between setting `false` and `true` leaves 0 active vehicles.

---

## 4. Approved Free-Core Feature Specifications

> **Core Product Policy:** **Zero Ads forever.** Keep core logging, unlimited historical logs, themes, service logs, and notifications clean and delightful without ad clutter.

### F1: Human-Crafted UI/UX Overhaul (Eliminate "Made by AI" Feel) `[APPROVED]`
- **Diagnosis from Current Repo Screenshots (`store_assets/screenshots/01..05.png`):**
  - Repetitive identical bordered cards (`#1E222D` + `0.8px #2D3342` border everywhere) and uniform rounded-square icon boxes.
  - Home dashboard uses 3 vertical launcher cards leaving ~40% dead space below, lacks bottom navigation, charts, recent-fill summary, or service alerts.
  - Unformatted numbers (`3520 km`, `₹15281`), mixed center/left field alignments on Upload, emoji strings (`➕`), and developer-style labels (`S.No / Run # *`, `Upload Fuel Log`).
- **Implementation Plan (Use Mobbin `redesign-screen` + Flutter responsive skills):**
  1. **Persistent App Shell (`MainShell`):** Clean Bottom Navigation Bar (`Home`, `Insights`, `+ Log`, `Logs`, `Utilities`) + prominent `+ Log` button/FAB so users navigate in 1 tap instead of bouncing through home launcher cards. Service is accessed via **Fuel/Service toggles** on the Log, Insights, and Logs pages — not a separate bottom nav tab.
  2. **Humanized Home Dashboard:**
     - Top bar with subtle branding, **Notification Bell (with unread badge)**, and **Settings** icon.
     - Refined Vehicle Hero Banner (tonal gradient, odometer badge, tap to switch).
     - Conditional **Service Due Alert Card** (shown when due soon / overdue).
     - **Hero KPIs + Mini Mileage Trend Chart + Latest Fill-Up Snapshot** card.
  3. **Visual Polish & Copy:**
     - Replace heavy 1px card borders everywhere with clean tonal surface elevation & generous whitespace.
     - Use `intl` `NumberFormat` (`3,520 km`, `₹15,281`) and `FontFeature.tabularFigures()` for crisp numeric alignment.
     - Replace technical wording (`"Upload Fuel Log"` $\rightarrow$ `"Save Fill-Up"`, `"S.No / Run # *"` $\rightarrow$ compact auto-numbered `"Entry #14"` chip with optional edit).
     - Add subtle `HapticFeedback.lightImpact()` on mode toggles/save and clean `fl_chart` (or custom painter) graphs on Insights/Calculations.
- **Pros & Cons:**
  - *Full Shell + Dashboard Redesign (Chosen):* **Pros:** Genuine Play Store-grade feel; fits new `Service Logs` & `Notifications` naturally; differentiates from ad-heavy competitors. **Cons:** Touches all main screens; requires careful Light/Dark QA.
  - *Minor CSS/Color Tweaks Only:* **Pros:** Faster. **Cons:** Still feels like an AI-generated launcher list.

---

### F2: Light, Dark, and System Theme Support `[APPROVED]`
- **Current Gap:** [`app_theme.dart`](lib/theme/app_theme.dart) defines only `darkTheme`, while views hardcode `Colors.white`, `Colors.white70`, `AppTheme.cardBg`, and `ThemeData.dark()` inside `showDatePicker`.
- **Implementation Plan:**
  - Add `ThemeProvider` (`ThemeMode.system` default; user selectable **System / Light / Dark** in Settings, persisted in `CacheService`).
  - Build `AppTheme.lightTheme` (`#F6F7FB` canvas, `#FFFFFF` cards, `#E2E6EF` subtle dividers, `#12151C` ink text, darkened accessible emerald/blue/amber/red metrics for WCAG contrast on white) + refined `AppTheme.darkTheme`.
  - Introduce `ThemeExtension<AppSemanticColors>` (`context.appColors`) and replace every hardcoded color across all views, dialogs, snackbars, and date pickers.
- **Pros & Cons:**
  - *`ThemeExtension` Semantic Tokens (Chosen):* **Pros:** Zero white-on-white contrast bugs; clean Light & AMOLED Dark parity; future-proof. **Cons:** Requires auditing every widget and dialog.
  - *Inline `isDark` ternaries:* **Pros:** Quick locally. **Cons:** High bug risk in modals/pickers.

---

### F3: Fuel Station Name & Remark Fields on Upload & Edit `[APPROVED]`
- **Schema & Model Changes:**
  - `ALTER TABLE public.fuel_logs ADD COLUMN IF NOT EXISTS station_name TEXT;`
  - `ALTER TABLE public.fuel_logs ADD COLUMN IF NOT EXISTS remark TEXT;`
  - Update [`FuelLog`](lib/models/fuel_log.dart), [`CsvService`](lib/services/csv_service.dart) (export + optional header import), `UploadView`, and `LogsView`.
- **UX Flow:**
  - **Upload Form & Edit Dialog:** Add optional **`Fuel Station`** field with 1-tap recent-station suggestion chips (populated from user's prior stations + common defaults like `IndianOil`, `HPCL`, `BPCL`, `Shell`, `Jio-bp`) and optional **`Remark`** field (e.g., `"Highway trip"`, `"City traffic"`).
- **Pros & Cons:**
  - *Nullable `TEXT` + Smart Suggestion Chips (Chosen):* **Pros:** Fast zero-friction entry; no GPS location permission needed (preserves strict privacy promise); works offline; unlocks future station-comparison insights. **Cons:** Minor spelling variations (`"HP"` vs `"HPCL"`) unless user taps chips.
  - *Normalized `stations` Table + GPS:* **Pros:** Canonical names. **Cons:** Requires location permissions, Privacy Policy changes, and extra joins.

---

### F4: Manage Logs — Mileage & Fuel Station on Cards + Tap-to-Open Detail Popup (Option A Locked) `[APPROVED]`
- **Context:** Supersedes `v2.17.0` (`9cec6df`) partial removal while keeping cycle secrets protected.
- **Approved UX (Option A):**
  - **Card List (`LogsView`):**
    - Shows: **Run #**, **Date**, **Full / Partial Badge**, **Fuel Cost**, **Volume (L)**, **Odometer**, **Fuel Type**, **Fuel Station Name** (chip if entered), and **Calculated Mileage (`km/l`)** (or `"In Tank"` / `"Partial"` when open).
    - Keeps `fuel_consumed` (`8.43 L used`), `distance_traveled`, and `cost_per_km` **hidden** from the Manage Logs cards and popup so per-run refill pairing stays obscured.
    - Removes cramped inline Delete icon from the card list to avoid accidental taps.
  - **Tap Any Card $\rightarrow$ Log Detail Pop-Up:**
    - Clean modal showing **all user-entered fields** (Run #, Date, Fill Mode, Fuel Type, Station Name, Fuel Cost, Volume, Odometer, Density, Remark) + **Mileage** (`calculatedMileage`) + **Edit** button (and **Delete** with confirmation inside Edit/Detail popup).
- **Pros & Cons:**
  - *Option A (Card shows Mileage + Station; Popup shows all inputs + Mileage + Edit):* **Pros:** Clean scannable cards; gives users requested mileage & station visibility + full remark inspection; keeps `fuel_consumed` hidden. **Cons:** 1 extra tap to edit compared to inline pencil button; exposes per-run mileage (`calculatedMileage`) on logs again (binary protected by Flutter AOT + `--obfuscate`).

---

### F5: New "Service Logs" — Merged via Fuel/Service Toggle (No Separate Tab) `[APPROVED — Updated 2026-11-30]`
- **Change from Original Design:** Service Logs are **no longer a separate bottom nav tab**. Instead, the Log Fill-Up page, Insights page, and Logs page each have an animated pill **Fuel / Service toggle (`ModeToggleBar`)** at the top.
  - `Log Fill-Up Page`: Toggle between Fuel form and Service form. Service Type uses a single-default **`'General Repair'`** dropdown + side **Manage** button (add/delete synced via `public.service_types` + `CacheService`, no inline dropdown `'Add...'` item), followed immediately by optional **`Service Name`** (`service_logs.service_name`). *(Fuel section mirrors this with a side Manage Fuel Types button for add/recolor/delete instead of inline dropdown `'Add...'`.)*
  - `Insights Page`: Toggle between Fuel insights and Service insights (`Align.topCenter` so short Service views align cleanly at top).
  - `Logs Page`: Toggle between Fuel log history and Service log history (no AppBar `+ Add` button, no KPI cards — mirrors the Fuel log list & empty state 1-to-1).
- **Database & Cache (`public.service_logs`):** *(Unchanged)*
  - Columns: `id UUID PK`, `user_id UUID FK`, `vehicle_id UUID FK ON DELETE CASCADE`, `service_date DATE NOT NULL`, `odometer NUMERIC(10,1) NOT NULL`, `service_type TEXT NOT NULL`, `service_center TEXT`, `total_cost NUMERIC(10,2) NOT NULL`, `next_due_km NUMERIC(10,1)`, `next_due_date DATE`, `notes TEXT`, `created_at TIMESTAMPTZ`, `updated_at TIMESTAMPTZ`.
  - RLS policy: `auth.uid() = user_id` + index `(vehicle_id, service_date DESC)`.
  - Offline local caching in `CacheService` (`cached_service_logs_<vehicleId>`).
- **Page Features:**
  - **KPI Summary Header:**
    1. **Total Service Cost** (all-time for active vehicle)
    2. **Recent Service Cost** (latest entry)
    3. **Next Service Due (KMs)** — computes remaining `next_due_km - latestOdometer` (with due-soon amber / overdue red state!)
    4. **Next Service Due (Date)** — computes days left until `next_due_date`
  - **CRUD:** Add Service Log modal/screen, chronological service history cards, tap to view/edit/delete service logs.
- **Pros & Cons:**
  - *Separate `service_logs` Table (Chosen):* **Pros:** Keeps fuel cycle calculations 100% isolated and clean; scales easily to EV & ICE maintenance. **Cons:** New table, RLS, model, and cache key required.
  - *Unified `logs` table:* **Pros:** One table. **Cons:** Pollutes odometer fuel cycle math and CSV exports.

---

### F6: Notifications Page, Phase 1.5 DB-Scheduled Push, Reminders, Wishes & Home Banner `[APPROVED]`
- **UI & Triggers:**
  - **Notifications Page (`NotificationsView`):** Opened via Bell Icon (unread badge) on Home. Displays Welcome message for new users, recent notification history (read/unread, clear/mark-read), and action tap (e.g., opens Service Logs or Upload).
  - **Home Screen Integration:** Dedicated **Service Due Banner** appears on Home whenever `next_due_km - latestOdometer <= 500 km` or `next_due_date - today <= 7 days` (or overdue).
  - **Automatic Engagement Categories:**
    1. *Welcome & Onboarding* (first sign-in)
    2. *Service Due Reminders* (km & date thresholds)
    3. *Gentle Fill-Up Check-in* (local scheduled nudge e.g. 14 days after last fill; rescheduled automatically on every new log)
    4. *Milestones & Seasonal/Festival Wishes* (e.g., 1,000 / 5,000 / 10,000 km tracked, best mileage record, and DB-scheduled festival/update wishes)
  - **Settings Toggle:** Allow user to mute/customize reminder frequency; update [`PRIVACY_POLICY.md`](PRIVACY_POLICY.md) to disclose local notification permission (`POST_NOTIFICATIONS`).

- **Phase 1.5 Technical Architecture (Supabase DB + Local Exact Alarms + Daily Background Sync):**
  - **Tables:**
    - `public.app_announcements` (`id`, `title`, `body`, `category`, `scheduled_at TIMESTAMPTZ`, `expires_at TIMESTAMPTZ`, `target_route`, `is_active`) — read-only RLS for authenticated users.
    - `public.user_notifications` (optional/sync read state per user) + local `CacheService` `seen_announcement_ids` deduplication.
  - **Delivery Packages:** `flutter_local_notifications` + `timezone` (converts Supabase UTC `scheduled_at` to device local timezone e.g. **IST**) + `workmanager` (lightweight periodic ~12–24h background fetch).
  - **How "On Time" Delivery Works:**
    1. On app open AND during periodic `workmanager` background sync, app fetches `app_announcements` where `is_active = true` and `expires_at > now()`.
    2. Future items (`scheduled_at > now`) are scheduled as exact OS local alarms (`zonedSchedule`) so they ring at the exact minute (e.g., 9:00 AM IST on Diwali/New Year) even if offline at that time.
    3. Already-due items (`scheduled_at <= now` and unseen) appear in the Notification Center and trigger once.

- **How You Push Notification Data Into the Database (Operations Guide):**
  1. **Method 1 — Supabase Dashboard GUI (Fastest, No Code):** Go to Supabase Dashboard $\rightarrow$ **Table Editor** $\rightarrow$ `app_announcements` $\rightarrow$ **Insert Row** $\rightarrow$ fill `title`, `body`, `category` (`wish`/`tip`/`update`), `scheduled_at` (e.g. `2026-12-31 18:30:00+00` for Jan 1 00:00 IST, or enter with `+05:30`), `expires_at`, `is_active = true` $\rightarrow$ Save.
  2. **Method 2 — SQL Editor (Batch Festival/Campaign Calendar):** Run one SQL `INSERT` script scheduling multiple festival/app-update announcements for the month ahead.
  3. **Method 3 — Optional Future Admin Helper:** Lightweight protected script/panel if you later want a form outside Supabase Dashboard.
  - *Important:* Always test announcement rows on **DEV Supabase** first before inserting into **PROD Supabase**.

- **Pros & Cons:**
  - *Phase 1.5 (DB + Local Alarms + `workmanager`):* **Pros:** ₹0 hosting cost; no Firebase setup or Google Services JSON needed; offline-capable alarms; fetches new wishes even when app isn't opened every day. **Cons:** OEM aggressive battery savers (Xiaomi/Realme/Samsung) may delay `workmanager` slightly; instantaneous minute-by-minute server push without prior sync requires Phase 2 (`FCM` + Edge Functions) later.

---

### F7: Unlimited Vehicle Add (Free) `[APPROVED — Updated 2026-11-27]`
- **Previous Rule:** 2-Vehicle Free Limit with grandfathering. **SUPERSEDED** by user instruction on 2026-11-27.
- **New Rule:** Vehicle add is **completely free and unlimited** for all users. No limit dialog, no grandfathering logic, no `user_entitlements` table needed.
- **Implementation:**
  1. [x] Removed `canAddVehicle` limit check in `GarageProvider` (`canAddVehicle => true`).
  2. [x] Removed `VehicleLimitDialog` widget and imports.
  3. [x] Removed quota label (`1/2 free`) from Settings "Add New Vehicle" card.
  4. [x] Removed `VehicleLimitDialog` guard from `VehicleBanner._showAddVehicleDialog`.
  5. [x] Removed unused `lib/widgets/vehicle_limit_dialog.dart`, `lib/models/user_entitlement.dart`, and `user_entitlements` client queries (history preserved on git).
- **Paid Future Note:** If Pro adds vehicle limits later, it will be on a separate `feat/pro-billing` branch; the Free tier stays unlimited for now.

---

### F8: Critical & 2-Backward-Version App Update Enforcement `[APPROVED]`
- **Goal:** Ensure users stay within the latest **3 supported releases** (`Current N`, `N-1`, `N-2`) and immediately prompt/require updates when a **critical update** is released or a user falls **> 2 versions behind** (`<= N-3`).
- **Implementation Plan:**
  1. **Supabase Version Control Table (`public.app_config` — Separate in DEV & PROD):**
     - Row (`platform = 'android'`):
       - `latest_version TEXT` (e.g. `'3.2.0'`)
       - `latest_build INT` (e.g. `28`)
       - `min_supported_build INT` (normally set to build of `N-2`; raised immediately to `latest_build` if a release is critical!)
       - `is_critical BOOLEAN`
       - `update_title TEXT`, `update_notes TEXT`
       - `play_store_url TEXT` (`https://play.google.com/store/apps/details?id=com.fuellogger.app`)
  2. **2-Backward-Version Rule & Client Check (`UpdateCheckerService`):**
     - Runs non-blockingly on Home launch (with short timeout).
     - Compare `AppVersion.buildNumber` vs `app_config`:
       - **Case 1 (`buildNumber < min_supported_build` — Critical OR > 2 versions behind):** Show **non-dismissible modal dialog** (blocks back button via `PopScope(canPop: false)`) with **"Update Now"** button opening Google Play (`market://details?id=...` + HTTPS fallback).
       - **Case 2 (`min_supported_build <= buildNumber < latest_build` — 1 to 2 versions behind):** Show **dismissible update banner / optional dialog** (*"Update Available"* with `"Update"` and `"Later"`).
       - **Case 3 (`buildNumber >= latest_build`):** Up to date — silent!
  3. **Google Play In-App Updates (`in_app_update` package — Optional Companion):**
     - Supports native Play Store Immediate (critical) and Flexible (soft) update flows on PROD builds installed via Google Play.
  4. **Offline & DEV Safety Guardrails:**
     - **Offline Protection:** If user has no internet (at a petrol pump), never block the app unless a previously cached verified `min_supported_build` already flagged this build as unsupported (and even then, optionally allow offline viewing/emergency logging or keep safe timeout!).
     - **DEV Protection:** Skip or show a mockable debug toggle on `AppConfig.isDev` so DEV testing is never locked out accidentally.
- **Pros & Cons:**
  - *Supabase `app_config` + Play Store Deep Link (+ optional `in_app_update`) (Chosen):* **Pros:** You control exact `min_supported_build` & critical flags instantly in Supabase (works for both Play Store and sideloaded DEV APKs!); supports exact 2-backward-version rule; zero cost. **Cons:** Requires disciplined update of `app_config` row whenever releasing a new Play Store build.

---

### F9: Fuel Cards & Utilities Hub (`Utilities` -> Dedicated Pages) `[APPROVED — Updated 2026-11-30]`
- **Utilities Hub Layout:** `Utilities` (`UtilitiesView`, position 5 in bottom nav) is a **5-option hub** linking to dedicated full pages:
  1. **Fuel Cards (`FuelCardsView`)** — full monthly budget card tracker (without the top-right AppBar `+ Add` / `Add Card` button; uses inline/empty-state `Add Fuel Card` button).
  2. **Pollution Certificate (`PollutionCertificateView`)** — see **F10** below.
  3. **Insurance (`InsuranceView`)** — see **F11** below.
  4. **Vehicle FC (`VehicleFcView`)** — see **F12** below.
  5. **Reports (`ReportsView`)** — see **F13** below *(hosts Data Backup CSV transfer moved from Settings + Duration/Category CSV & PDF Report Generator)*.
- **Purpose:** Users track monthly spending limits on physical fuel cards (HPCL, BPCL, etc.), with automatic monthly resets.
- **Database (`public.fuel_cards`):**
  - Columns: `id UUID PK`, `user_id UUID FK`, `card_name TEXT NOT NULL`, `card_limit NUMERIC(12,2)`, `limit_used NUMERIC(12,2)`, `is_primary BOOLEAN DEFAULT false`, `reset_day_of_month INT (1–31)`, `last_reset_at TIMESTAMPTZ`, `created_at TIMESTAMPTZ`, `updated_at TIMESTAMPTZ`.
  - Partial unique index: `idx_one_primary_card_per_user ON fuel_cards(user_id) WHERE is_primary = true` — only one primary card per user.
  - RLS: `auth.uid() = user_id`.
  - FK link: `fuel_logs.fuel_card_id UUID REFERENCES fuel_cards(id) ON DELETE SET NULL` — tracks which card was used per fill-up.
- **Primary Card Selection:** User sets one card as primary in Utilities. Home page "Fuel Card Limit" box shows primary card's remaining balance.
- **Auto-Reset Logic:**
  - Each card stores `reset_day_of_month` (1–31). Days 29/30/31 auto-fallback to last day of shorter months.
  - Track `last_reset_at` timestamp — on app open/refresh, check if `last_reset_at` month is before the current month's reset date → reset `limit_used` to 0.
  - Client-side check (no pg_cron needed).
- **Fuel Fill-Up Integration:**
  - Optional fuel card dropdown on Log Fill-Up page (next to date field).
  - When selected, `limit_used += fuel_cost` on save.
  - If editing/deleting a fill-up linked to a card, adjust `limit_used` accordingly.
- **CRUD:** Add (modal with card name, limit, reset day), Edit (tap card), Delete (swipe/long-press + confirm).
- **Pros & Cons:**
  - *Client-Side Reset + FK Link (Chosen):* **Pros:** Zero server cost; works offline; immediate feedback on remaining limit; simple to implement. **Cons:** If user doesn't open app for months, multiple resets happen on first open (but that's correct behavior — limit should reset each missed month).

---

### F10: Pollution Certificate (PUC) Tracker `[APPROVED — 2026-11-28]`
- **Entry Point:** **Utilities Hub $\rightarrow$ Pollution Certificate** (`PollutionCertificateView`).
- **Scope:** Tracked **per vehicle** (switchable directly on page via vehicle banner/selector).
- **Inputs Collected:**
  1. **PUC Expiry Date** (`puc_expiry_date DATE` nullable column on `public.vehicles`)
  2. **Renewal Frequency** (`puc_renewal_months INT DEFAULT 6` on `public.vehicles` — preset chips for **3, 6, 12 months**)
- **Features & UX:**
  - Live status banner showing **Valid** (Green), **Expiring Soon** (Yellow $\le 15$ days), **Expired** (Red), or **Not Set**, with exact day countdown.
  - 1-tap **"Renewed Today (+N months)"** helper button and Save / Clear controls with offline `CacheService` fallback.
  - Surfaces expiring/expired PUC reminders via `NotificationService` inbox under existing reminder controls + status badge on the Utilities Hub card.
- **Database Safety:** Nullable columns added idempotently in `006_v3_service_types_puc.sql` — 100% backwards-compatible with `v2.17.2` on PROD.

---

### F11: Vehicle Insurance Tracker (`Utilities -> Insurance`) `[APPROVED — 2026-11-30]`
- **Entry Point:** **Utilities Hub $\rightarrow$ Insurance** (`InsuranceView`, with top-left AppBar `VehicleAppBarTitle` dropdown).
- **Multi-Policy Per Vehicle:** Users can add, edit, and delete multiple insurance policies per vehicle (`Comprehensive`, `Third-Party`, renewals, etc.).
- **Inputs Collected:**
  1. **Insurance Name** (`insurance_name TEXT NOT NULL`)
  2. **Valid From** (`valid_from DATE NOT NULL`)
  3. **Valid To** (`valid_to DATE NOT NULL`, validated `>= valid_from`)
- **Features & Storage:** Live policy status badges (`Valid` green, `Expiring Soon` yellow $\le 15$ days, `Expired` red, `Upcoming` blue), `NotificationService` alerts, `public.vehicle_insurances` table (`007_v3_insurance_fc_service_name.sql`), and offline `CacheService`.

---

### F12: Vehicle FC (Fitness Certificate) Tracker (`Utilities -> Vehicle FC`) `[APPROVED — 2026-11-30]`
- **Entry Point:** **Utilities Hub $\rightarrow$ Vehicle FC** (`VehicleFcView`, with top-left AppBar `VehicleAppBarTitle` dropdown).
- **Inputs Collected (Per Vehicle):**
  1. **Valid From** (`fc_valid_from DATE`, **Optional**)
  2. **Valid To** (`fc_valid_to DATE`)
  3. **Renewal Frequency** (`fc_renewal_months INT`, **Optional** clearable presets: **1 Yr, 2 Yr, 5 Yr, 15 Yr**)
- **Features & Storage:** Live countdown hero card (`Valid` green, `Expiring Soon` yellow $\le 30$ days, `Expired` red, `Not Set` muted), quick `"Renew FC"` action when frequency is set, `NotificationService` alerts, and backwards-compatible nullable columns on `public.vehicles` (`007_v3_insurance_fc_service_name.sql`) + offline cache.

---

### F13: Reports & Data Backup (`Utilities -> Reports`) `[APPROVED — 2026-11-30]`
- **Entry Point:** **Utilities Hub $\rightarrow$ Reports** (`ReportsView`, with top-left AppBar `VehicleAppBarTitle` dropdown).
- **Card 1 — Data Backup & CSV Transfer:** Moved cleanly out of Settings (`Import CSV` via `CsvImportSheet` + `Download CSV` for active vehicle).
- **Card 2 — Generate Report:**
  - **Duration Filter:** `This Month`, `Last Month`, `Custom Range (From – To)`.
  - **Data Filter:** **`Fuel`**, **`Service`**, or **`Both (Fuel + Service)`**.
  - **Format:** **`.csv`** *(Sectioned `Fuel` / `Service` export preserving Fuel CSV privacy exclusions)* or **`.pdf`** *(generated offline via pure-Dart `pdf` package with header, vehicle name, date range, KPI totals, and formatted table(s))*, saved with `FilePicker.saveFile`.

---

## 5. Held Feature (`[ON_HOLD]`): EV Mileage & Efficiency Calculations

> **Status:** `[ON_HOLD]` — **Do NOT implement in current DEV sprint.** Clarify calculation method with user first.

### Options Ready for Future Decision
1. **Method 1 — Full-Charge-to-Full-Charge (`100% → 100%`) Cycle** *(Matches existing Petrol forward-linking engine)*:
   - Log `Energy Added (kWh)`, `Charging Cost (₹)`, `Odometer (km)`, `Charger Type` (`Home AC` / `DC Fast`), and `Full Charge (100%)` `'F'` vs `Partial Top-Up` `'P'`.
   - Closed cycle outputs: **`km/kWh`**, **`Wh/km`**, **`₹/km`**, **`₹/kWh`**.
   - *Pros:* 100% accurate billed energy (includes real AC$\rightarrow$DC charger losses). *Cons:* Needs occasional 100% charges to close a cycle.
2. **Method 2 — Battery Capacity + Start/End SOC `%` Delta Estimation**:
   - Store vehicle `battery_capacity_kwh` once; log `start_soc %` $\rightarrow$ `end_soc %` for `20% → 80%` partial charges.
   - *Pros:* Estimates efficiency on every partial charge. *Cons:* Approximate due to charging losses (10–15%), BMS reserve, and battery degradation.

---

## 6. Future Paid Application Strategy (`Tadren Pro`, formerly `Fuel Logger Pro`) & Separate Chat Workflow

### 6.1 Architectural Strategy: ONE App + Play Billing IAP (`feat/pro-billing`) + Separate Chat
- **Why ONE Play Store App (`com.fuellogger.app`) instead of a separate paid APK (`com.fuellogger.app.pro`):**
  1. Preserves all Closed Testing work (12 testers $\times$ 14 days does NOT have to be repeated for a new listing!).
  2. Keeps 100% of users, reviews, ratings, and Play Store SEO in one place.
  3. Users upgrade in 1 tap without losing logs or reinstalling.
- **How Separate Chat Maintenance Works Cleanly:**
  1. **Shared Contract:** Both the **Free Core Chat** and the future **Paid/Pro Chat** read this `Plannings.md`.
  2. **Branch Isolation:** Free updates build on `feat/v3-dev` $\rightarrow$ `main`; Paid/Pro work runs in a **separate Paid Chat** on branch **`feat/pro-billing`** (using `in_app_purchase`, `user_entitlements` table in Supabase, and Play Console Billing).
  3. **Pricing Direction:** One-time Lifetime **Tadren Pro** unlock (e.g., ₹199–₹349 / \$3.99–\$4.99) and/or optional low annual plan for cloud-storage features — **ZERO ads**.

### 6.2 Free vs. Paid Feature Separation Matrix *(Everything Core Free First — Updated 2026-11-30)*
| Feature Area | **FREE** *(Build Everything Free First in DEV)* | **FUTURE PAID — `Tadren Pro`** *(Separate Paid Chat Later)* |
| :--- | :--- | :--- |
| **Vehicles** | **Unlimited Vehicles** (Free for all users) | Family/Fleet Shared Garage |
| **Fuel & EV Logging** | Unlimited logs, Station & Remarks, Manage Logs Popup, Manage Fuel Types on Upload, CSV Import/Export | **Receipt / Bill Photo Attachments + OCR Auto-Fill** *(covers Storage/AI costs)* |
| **Themes & UI** | Human-crafted Mobbin-guided UI/UX, Light / Dark / System Mode picker, animated toggles & nav | Extra accent packs / home widgets *(nice-to-have)* |
| **Service Logs** | Service Logs (`General Repair` + custom types, optional Service Name), Next due km/date, Home Banner | **Multi-Part Maintenance Schedules & Reminder Presets** |
| **Notifications** | Welcome, Service Due, PUC/Insurance/FC expiry alerts, nudges, DB-scheduled wishes | Advanced custom multi-interval service alerts |
| **Analytics & Reports** | Core KPIs, per-fuel & per-service charts, **CSV & PDF Reports (`Fuel` / `Service` / `Both` by Date Range)** | **Multi-Vehicle Fleet/Tax Expense PDFs**, Station efficiency/price rankings, Fuel vs. EV savings analyzer, **Automated Google Drive Cloud Backup** |
| **Utilities & Documents** | 5-page Utilities Hub: Fuel Cards (monthly auto-reset), **PUC**, **Multi-Policy Insurance**, **Vehicle FC**, **Reports & Data Backup** | **Scanned Insurance / PUC / FC / RC Document Photo & PDF Vault** *(cloud file storage)* + Multi-card reimbursement exports |
| **Updates & Ads** | Critical + 2-backward-version update guard • **ZERO Ads** | **ZERO Ads** |

---

## 7. Phased Release & Execution Roadmap

```mermaid
flowchart LR
    S0["Step 0: Backup (Done)<br/>Tag + Keys + DB"] --> M1["Milestone 1 (DEV)<br/>is_active Fix + Force Update"]
    S0 -.->|"User bug in Closed Test / Prod"| HF["Track A: Hotfix on main<br/>(hotfix/v2.17.x -> Prod AAB)"]
    M1 --> M2["Milestone 2 (DEV)<br/>Themes + UI/UX Overhaul"]
    M2 --> M3["Milestone 3 (DEV)<br/>Station/Remark + Logs Popup"]
    M3 --> M4["Milestone 4 (DEV)<br/>Service Logs + Notifications"]
    M4 --> M5["Milestone 5 (DEV)<br/>v3.0.0+24 QA Build"]
    M5 --> M6["Milestone 6 (DEV)<br/>v3.1.0+25: Nav + Fuel Cards"]
    M6 --> M7["Milestone 7 (DEV)<br/>v3.2.1+27: UI Polish +<br/>Service Types + PUC Page"]
    M7 --> M8["Milestone 8 (DEV)<br/>v3.3.0+28: UX Upgrade, Back Guard,<br/>Insurance, Vehicle FC & Reports"]
    M8 --> M9["Milestone 9 (DEV • Post-Publish)<br/>Change #1: Tadren Rebrand & Sample 19A"]
    M9 --> M10["Milestone 10–10.2 (DEV • Post-Publish)<br/>Cockpit UI, Signal Red & Symmetry"]
    M10 --> M103["Milestone 10.3 (DEV • v3.4.3+32)<br/>OLED Borderless (#0E0E12), Profiles,<br/>Input HUD, Marks & Red Reports"]
    M103 --> M104["Milestone 10.4 (DEV • v3.4.4+33)<br/>Signal-Red Tachometer Pull-to-Refresh (R1)"]
    M104 --> M105["Milestone 10.5 (DEV • v3.4.5+34)<br/>Floating Nav, BUG-02/03, Driving Licence<br/>& Firebase Telemetry"]
    M105 --> QAGate["Gate 2: All DEV Features<br/>Developed & Tested"]
    PlayDec8["Gate 1 (~Dec 8, 2026):<br/>Google Approves Production"] --> M9
    PlayDec8 --> ProdV3["Prod v3.x.0 Release<br/>(Only After Both Gates + User OK)"]
    QAGate --> ProdV3
    ProdV3 --> PaidChat["Separate Paid Chat<br/>Play Billing + Tadren Pro"]
```

### Ordered Development Milestones (DEV Only)
1. **Step 0 — Backup Baseline:** `[DONE — Verified 2026-11-26]` Tag `v2.17.2-build23`, pushed `backup/v2.17.2-pre-v3`, archived gitignored keystores/symbols/AAB plus PROD & pre-v3 DEV Supabase SQL/JSON/CSV snapshots locally in `FuelLogger-Backups\v2.17.2-build23\`, and branched `feat/v3-dev` while keeping `main` frozen for Track A PROD hotfixes.
2. **Milestone 1 — Core Guardrails & Bugfix (`DEV`):** `[DONE on feat/v3-dev]`
   - [x] Fix `vehicles.is_active` (`set_active_vehicle` RPC in `001_v3_milestone1.sql` + partial index + `GarageProvider`).
   - [x] Implement 2-vehicle free limit (`user_entitlements` Option B grandfathering for existing accounts + `VehicleLimitDialog`).
   - [x] Implement `app_config` + critical / 2-backward-version update prompt (`UpdateCheckerService` + `UpdateDialog` with DEV bypass).
3. **Milestone 2 — Theme Engine & Human-Crafted UI/UX Overhaul (`DEV`):** `[DONE on feat/v3-dev]`
   - [x] `ThemeProvider` + `AppTheme.lightTheme` / AMOLED `darkTheme` + `ThemeExtension<AppSemanticColors>`.
   - [x] `MainShell` bottom navigation + `NavigationRail` + docked Log action + Home dashboard redesign + `CalculationsView` trend chart (`fl_chart`) + `Formatters` & haptics.
4. **Milestone 3 — Station Name, Remark & Manage Logs Popup (`DEV`):** `[DONE on feat/v3-dev]`
   - [x] SQL migration (`002_v3_milestone3_station_remark.sql`), `FuelLog`, privacy-safe `CsvService`, `UploadView` chips, `LogsView` card restoration (`Station` + `Mileage` only, keeping `fuel_consumed` hidden) + tap-to-open Detail Popup with Edit/Delete.
5. **Milestone 4 — Service Logs & Phase 1.5 Notifications (`DEV`):** `[DONE on feat/v3-dev]`
   - [x] `003_v3_milestone4_service_notifications.sql` (`service_logs` + `app_announcements`) + `ServiceLogsView` + Home Service Due Banner.
   - [x] `NotificationsView` + `NotificationService` (`flutter_local_notifications`, `inexactAllowWhileIdle`) + `Workmanager` 12h sync + Settings notification toggles + `PRIVACY_POLICY.md` update.
6. **Milestone 5 — Full DEV Verification & Build:** `[DONE on feat/v3-dev • Pending Device QA]`
   - [x] `dart analyze lib test` (`No issues found!`), `flutter test` (`+15: All tests passed!`), DEV APK foreground build (`app-dev-release.apk`, `57.42 MB`), real-device QA by user pending DEV SQL run & optional DEV Google Web Client ID.
7. **Milestone 6 — DEV Review Changes (`v3.1.0+25`):** `[DONE on feat/v3-dev • Pending DEV SQL Run & Device QA]`
   - [x] **P1:** Enabled DEV Google Sign-In (`376743404421-m2qcvgn1r17rkefqdl541o7lh8q8fnrn.apps.googleusercontent.com` in `env_dev.dart`, cleaned `LoginView` pending dialog, added `com.fuellogger.app.dev://auth` redirect handling). *(User to add `com.fuellogger.app.dev://**` & `fuellogger://**` redirect URLs and enable Google provider in DEV Supabase Dashboard.)*
   - [x] **P2:** Home page — tighter top spacing (`top: 4`), reduced `VehicleBanner` glow by >60% (`blurRadius: 16 -> 6`, opacity `0.32 -> 0.12`), added **Fuel Card Limit** + **Service Due** metric boxes, added **Latest Service** card, fixed Latest Fill-Up `'See all'` tab index (`-> 2`).
   - [x] **P3:** Bottom nav & `NavigationRail` reordered — `Home, Insights, + Log, Logs, Utilities` (removed `Service` tab; fixed narrow-screen bottom bar overflow).
   - [x] **P4:** Settings — renamed `Appearance` -> `Theme Mode`, removed 2-vehicle limit (unlimited), fixed vehicle rename cache/customization sync, fixed `handle_new_user()` trigger + Data API `GRANT`s in `005_v3_fix_new_user_trigger.sql` (cures DEV HTTP 403 on `vehicles` & `fuel_types`).
   - [x] **P5:** Log Fill-Up — added `Fuel` / `Service` `SegmentedButton` toggle (`UploadView` + shared `ServiceFormBody`), added optional Fuel Card dropdown next to Date (hidden when user has no cards).
   - [x] **P6:** Insights — added `Fuel` / `Service` toggle, reordered Fuel boxes (`2B = Total Fuel Volume`, `4A = Best Mileage`, `4B = Lowest Mileage`), added Maintenance Overview KPIs + `Service Spend Trend` chart + Breakdown by Service Type.
   - [x] **P7:** Logs — added `Fuel` / `Service` toggle, embedded service KPIs & `ServiceLogCard` history, added Fuel Card detail/edit link on fuel logs.
   - [x] **P8:** New `UtilitiesView` — Fuel Cards feature (`FuelCard` model, `fuel_cards` table + `set_primary_fuel_card` RPC, monthly auto-reset day `1–31` with short-month fallback, fill-up deduction/edit/refund adjustments).
   - [x] **SQL:** Created `004_v3_fuel_cards.sql` + `005_v3_fix_new_user_trigger.sql` (including explicit `GRANT`s curing DEV 403 errors). *(Pending manual execution of `001`, `003`, `004`, `005` in DEV SQL Editor.)*
   - [x] **QA:** `dart analyze lib test` (`No issues found!`), `flutter test` (`23/23` tests passing across `milestone1_test.dart`, `milestone2_to_4_test.dart`, `milestone6_test.dart`), foreground DEV APK build (`app-dev-release.apk`, `57.95 MB`), and GitHub push on `feat/v3-dev`.
   - **Full Specification:** See [`dev_review_plan.md`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/dev_review_plan.md)
8. **Milestone 7 — DEV UI Polish, Service Types & Pollution Certificate (`v3.2.0+26`):** `[DONE on feat/v3-dev • Pending DEV SQL Run & Device QA]`
   - [x] **P7.1 Home Page:** Shrank `"No fill-ups logged yet"` empty box to compact `_LatestServiceCard` layout; converted both empty-state `Log` actions to solid red-bg (`accentPrimary`) / white-text `Log` buttons; added optional `iconColor` on `MetricTile` so **Service Due** icon is **Yellow** (`#FFD54F` dark / `#F9A825` light) and **Fuel Card Limit** icon uses **Purple** (`#AB47BC` dark / `#8E24AA` light).
   - [x] **P7.2 Bottom Nav Animations:** Animated all bottom nav items on selection (`AnimatedScale` + `AnimatedSwitcher` + expanding pill + `AnimatedDefaultTextStyle`) plus `+ Log` press scale micro-animation (`MainShell`).
   - [x] **P7.3 Settings Consolidation & Version String:** Consolidated inline Vehicle Switcher (`Select Vehicle`) + Add New Vehicle (`Create`) + Delete Current Vehicle into the single **Vehicle Customization** card; enforced exact 8-card order (`1. Theme mode, 2. Vehicle customization, 3. Manage fuel types, 4. Notifications & reminders, 5. Data backup, 6. Account, 7. User guide, 8. Developer support`); updated `AppVersion.display` to `"Fuel Logger - #.#.# (#)"` (`"Fuel Logger - 3.2.0 (26)"`).
   - [x] **P7.4 Service Type Dropdown (`General Repair` Default):** Removed 7 chips + extra text box in `ServiceFormBody`; replaced with `Service Type *` dropdown defaulting strictly to `'General Repair'`, with Add & Manage/Delete type options backed by `public.service_types` + `CacheService`.
   - [x] **P7.5 Insights Service Top Alignment:** Replaced `Center` with `SingleChildScrollView -> Align(alignment: Alignment.topCenter)` in `CalculationsView` (plus `HomeView`, `UploadView`, `SettingsView`, `LogsView`, `FuelCardsView`, `PollutionCertificateView`) and wrapped card header titles in `Expanded` for narrow-screen overflow protection.
   - [x] **P7.6 Logs Service Parity:** Removed top-right `+ Add` AppBar button and removed KPI tiles/headers from `_ServiceLogsTabContent` in `LogsView` so Service mirrors Fuel 1-to-1.
   - [x] **P7.7 Utilities 2-Option Hub & Fuel Cards Page:** Converted `UtilitiesView` into a 2-option hub (**Fuel Cards** & **Pollution Certificate**); moved Fuel Cards to dedicated `FuelCardsView` without top-right `+ Add`/`Add Card` AppBar button; linked Home's Fuel Card tile directly to `FuelCardsView`.
   - [x] **P7.8 Pollution Certificate (`PUC`) Page (`F10`):** Added per-vehicle `PollutionCertificateView` collecting PUC expiry date + renewal frequency (`3, 6, 12` months), live status countdown, 1-tap renew (`Renewed Today`), Notification alerts (`<=15d` / expired via `pucDue`), and offline cache; updated `PRIVACY_POLICY.md`.
   - [x] **SQL (`006` Verified):** Created & verified [`supabase_migrations/006_v3_service_types_puc.sql`](supabase_migrations/006_v3_service_types_puc.sql) on DEV Supabase (`service_types` table + `vehicles.puc_expiry_date` & `puc_renewal_months` + GRANTs/RLS + updated `handle_new_user()` + `app_config` `3.2.0+26`).
   - [x] **Fuel Card Remaining Balance Color (`3.2.1+27`):** Added `FuelCard.remainingPercent`, `FuelCardStatus` (`healthy` / `low` / `critical`), and `FuelCardStatusColor` so Fuel Card values color **Green** (`50–100%` left), **Yellow** (`<50%` left), and **Red** (`<25%` left) across `HomeView`, `UtilitiesView`, and `FuelCardsView` while keeping Home's Purple card icon.
   - [x] **QA (`3.2.1+27`):** Bumped version to `3.2.1+27` (`version.dart` + `pubspec.yaml`), updated `instructions.md`, verified `dart analyze lib test` (`No issues found!`) + `flutter test` (`+34: All tests passed!`), built foreground DEV APK (`app-dev-release.apk`, `58.2 MB`, `61009898` bytes), and pushed to `origin/feat/v3-dev`.
   - **Full Specification:** See [`milestone7_review_plan.md`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/milestone7_review_plan.md)
9. **Milestone 8 — Global Nav, UI/UX Elevation, Insurance, Vehicle FC & Reports (`v3.3.0+28`):** `[DONE on feat/v3-dev • DEV SQL Verified • Pending Device QA]`
   - [x] **P8.0 Dedicated UI/UX Craftsmanship Pass:** Loaded Flutter responsive/architecture skills (`flutter-build-responsive-layout`, `flutter-fix-layout-issues`, `flutter-apply-architecture-best-practices`, plus Mobbin skill workflow) and elevated spacing rhythm, tonal contrast, custom controls (`ModeToggleBar`, creative `Theme Mode` preview tiles, `VehicleAppBarTitle`), and interactive polish across all Milestone 8 screens. *(Note: Mobbin MCP returned a paid-plan prompt during search so visual patterns stayed purely within Fuel Logger's own design tokens.)*
   - [x] **P8.1 Common Back Guard & AppBar Vehicle Switcher:** Implemented `PopScope` in `MainShell` (non-Home tabs jump to Home on Back; Home uses 2-tap `"Press back again to exit"` SnackBar guard); added Option A `VehicleAppBarTitle` dropdown (`PageTitle • Vehicle ▾`) across all vehicle-dependent pages (`Insights`, `Logs`, `Upload`, `PUC`, `Insurance`, `Vehicle FC`, `Reports`).
   - [x] **P8.2 Home Service Due & Latest Service Align:** Updated separator to `|` (`km | days`), hid extra `"Due at..."` subtitle (`subtitle: null`), wrapped `_LatestServiceCard`'s badge in `Expanded` so `"See all"` aligns flush top-right matching `_LatestFillCard`, and displayed optional `serviceName`.
   - [x] **P8.3 Settings Overhaul:** Removed Theme Mode description line, replaced `SegmentedButton` with custom 3-tile visual Theme Picker (`System`, `Light`, `Dark`), removed `Manage Fuel Types` card, removed `Inbox` button from Notifications card, and removed `Data Backup` card cleanly (exact 6-card order: `Theme Mode` $\rightarrow$ `Vehicle Customization` $\rightarrow$ `Notifications` $\rightarrow$ `Account` $\rightarrow$ `User Guide` $\rightarrow$ `Developer Support`).
   - [x] **P8.4 ModeToggleBar & Fuel/Service Form Upgrades:** Built custom animated `ModeToggleBar` replacing stock `SegmentedButton` on `UploadView`, `CalculationsView`, and `LogsView`; removed `Add Custom Fuel Type...` from Fuel dropdown and added right-side **Manage Fuel Types** settings button (add/recolor/delete); removed `Add Service Type...` from Service dropdown and added optional **`Service Name`** input directly below `Service Type *` (`service_logs.service_name`).
   - [x] **P8.5 Utilities 5-Card Hub (`UtilitiesView`):** Added **Insurance**, **Vehicle FC**, and **Reports** hub cards with live status pills alongside **Fuel Cards** and **Pollution Certificate**.
   - [x] **P8.6 Insurance Page (`F11`):** Built `InsuranceView` supporting multiple policies per vehicle (`Insurance Name`, `Valid From`, `Valid To`), Add/Edit/Delete CRUD, expiry badges & `NotificationService` alerts.
   - [x] **P8.7 Vehicle FC Page (`F12`):** Built `VehicleFcView` (`Valid From` optional, `Valid To`, `Renewal Frequency` optional clearable presets `1/2/5/15 Yr`), `<= 30 days` warning banner & quick renew.
   - [x] **P8.8 Reports & Data Backup (`F13`):** Built `ReportsView` hosting moved **Data Backup & CSV Transfer** card + **Generate Report** card filtered by Duration (`This Month`, `Last Month`, `From – To`), Data (`Fuel`, `Service`, `Both`), and Document Format (`.csv`, `.pdf` via pure-Dart `pdf` package added with `flutter pub add pdf`).
   - [x] **SQL:** Created `supabase_migrations/007_v3_insurance_fc_service_name.sql` (`service_logs.service_name`, `vehicles.fc_valid_from/fc_valid_to/fc_renewal_months`, `public.vehicle_insurances` table + RLS/GRANTs + `app_config` `3.3.0+28`) and verified on DEV Supabase.
   - [x] **QA:** Bumped version to `3.3.0+28` (`version.dart` + `pubspec.yaml`), updated `instructions.md` & `PRIVACY_POLICY.md`, verified `dart analyze lib test` (`No issues found!`), `flutter test` (`test/milestone8_test.dart` + full suite), foreground DEV APK build (`--flavor dev`), and push to `origin/feat/v3-dev`.
   - **Full Specification:** See [`milestone8_review_plan.md`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/milestone8_review_plan.md)
10. **Milestone 9 — Brand & Logo Rebrand (`Fuel Logger` $\rightarrow$ `Tadren` • Change #1):** `[DONE on feat/v3-dev • 3.4.0+29 • Pending Gate 1/2 PROD Cutover]`
    - [x] Pre-staged assets promoted on `feat/v3-dev` cleanly (Track A `main` remains untouched until Play Store Production gate passes).
    - [x] Applied staged **Sample 19A** image pack from [`store_assets/tadren_rebrand_assets/`](store_assets/tadren_rebrand_assets/) into `assets/`, `android/app/src/main/res/` (true `mipmap-anydpi-v26` Adaptive Icons & `launch_background.xml`), and `store_assets/`.
    - [x] Updated app labels (`"Tadren (DEV)"` / `"Tadren"`), slogans, copy, PDFs (`ReportService`), notifications (`NotificationService`), `PRIVACY_POLICY.md`, and `AppVersion.display` (`"Tadren - 3.4.0 (29)"`) per **Section 8 (Change #1)** while preserving `com.fuellogger.app`/`.dev` and existing OAuth redirect schemes.
11. **Milestone 10 — Handcrafted Cockpit UI/UX Overhaul (Change #2):** `[DONE on feat/v3-dev • 3.4.0+29 • Tested via 54 Passing Unit/Widget Tests]`
    - [x] Implemented **Cockpit Dark (`#0B0B0C` / `#151517` / `1px #262629` + Option A)** and **Swiss Light (`#F4F4F0` / `#FFFFFF` / `1px #DCDCD8` Option C)** themes in [`lib/theme/app_theme.dart`](lib/theme/app_theme.dart) paired with `#E63946` / `#D62839` Racing Red accent.
    - [x] Bundled offline `Space Grotesk` + `JetBrains Mono` `.ttf` fonts in `assets/fonts/` (`FontFeature.tabularFigures()`) and migrated Material icons to `phosphoricons_flutter` (`1.1.1`).
    - [x] Rebuilt Onboarding (`LoginView` **1A** minimalist watermark stage without copy/pills/footer version), Borderless Hero Home (`HomeView`), One-Handed Fill-Up Sheet (`UploadView` modal w/ custom big-key keypad + `System`/`Cockpit` keyboard toggle), Unified `"All | Fuel | Service"` Vertical Timeline (`LogsView` tab labeled `Logs` w/ AppBar PDF trigger), and Spec/Glovebox styling (`CalculationsView`, `UtilitiesView`, `SettingsView`, `MainShell`) per **Section 8 (Change #2)**.
12. **Milestone 10.1 — Cockpit UI/UX Exact Mockup Parity Polish (Change #2 Visual Audit):** `[DONE on feat/v3-dev • 3.4.1+30]`
    - [x] Enforced **Option A Color Discipline** (`#F4F4F2` / `#8A8A8E` neutral stats; `#3DDC84` strictly mileage/healthy fuel card; `#FFB020` strictly service alerts/partial; `#E63946` strictly CTA/trend/overdue; removed indiscriminate `#4EA8DE` blue & rainbow card tints) + fixed `textSecondary` (`#B2B2B6`) / `textMuted` (`#8A8A8E`) / `surfaceElevated` (`#1C1C1F`) contrast in [`lib/theme/app_theme.dart`](lib/theme/app_theme.dart).
    - [x] **Navigation & Controls (`MainShell` & `ModeToggleBar`):** Removed translucent capsule boxes behind selected bottom nav icons, switched `Logs` tab icon to `listBullets`, and slimmed segmented bars to `32–36px` (`text-only` on `Upload`, `Logs`, and `Insights`).
    - [x] **Onboarding (`LoginView` 1A):** Re-balanced vertical lockup (`TAD / REN` watermark behind logo on locked Matte Carbon `#0B0B0C` stage), tinted `BIKE • CAR • FLEET` Racing Red, switched CTAs to full `StadiumBorder()` pills, rendered custom 4-color Google `'G'` vector, and brightened Guest pill contrast + leading user icon.
    - [x] **Home (`HomeView`):** Fixed **`ODD` -> `ODO`**, aligned `ODO` top-right & stacked `LAST` + `COST/KM` opposite the `44px` hero figure, rendered full edge-to-edge sparkline with left-aligned `AVG`, added vehicle icons inside pills, used muted corner icons + `#runId` badge on `Last Fill-Up`, and refined compact `LATEST SERVICE` row.
    - [x] **One-Handed Fill-Up Sheet (`UploadView`):** Eliminated vertical overflow pushing **`Mark Fill-Up`** off-screen by unifying `[Vehicle ▾] + [Fuel | Service] + ×` on Row 1, inline `[Fuel Card ▾]` popup chip beside `[Full Tank | Partial]` & `[Date]` on Row 2, compact ODO/Cost/Litres tiles, removing `ACTIVE:` keypad toolbar, moving Entry `#` inside `Optional`, and pinning Keypad + `[⌨] [✓ Mark Fill-Up]` visibly with zero scroll at `360×780+`.
    - [x] **Timeline, Insights, Utilities & Settings:** Rebuilt `_FuelTimelineCard` & `ServiceLogCard` to compact hairline nodes, applied Option A discipline + clean dot-free red trend on `CalculationsView` (`Fuel` + `Service` tabs), restyled `UtilitiesView` top card (`1px #262629`, right-aligned balance) + bare-icon 2-line Glovebox rows w/ trailing mono status badges, and compacted `SettingsView` (`Cockpit | Swiss Light | System`, inline `+ Add Vehicle` dialog + auto-saving dots/bare icons, single hairline-divided bottom card w/ inline `AppVersion.display`).
    - [x] **Secondary Sub-Pages, Modals & Sheets (100% App Parity):** Removed legacy gradient `VehicleBanner` from `PollutionCertificateView`, stripped `#AB47BC` / `distanceBlue` (`#4EA8DE`) tints & container bloat across `FuelCardsView`, `PollutionCertificateView`, `InsuranceView`, `VehicleFcView`, `ReportsView`, `NotificationsView`, `UserGuideSheet`, `CsvImportSheet`, `UpdateDialog`, `VehiclePickerSheet`, `EmailAuthSheet`, and `ServiceFormBody` (`12px` hairline cards, bare icons, Option A colors).
    - [x] **QA & Multi-Theme Verification (`v3.4.1+30`):** Bumped `version.dart` + `pubspec.yaml` to `3.4.1+30`, applied DEV `009_v3_tadren_app_config_3_4_1.sql` (`qjwuajdcyrdlnjplvtsr` only), passed `dart analyze lib test` + 58 unit/widget parity tests (`HomeView` `'ODO'`, `UploadView` zero-scroll button bounds, Cockpit Dark & Swiss Light renders), and verified DEV release APK.
13. **Milestone 10.2 — Signal Red Lock, Home Vehicle Graph Color, Fuel Grade Color Binding & Card/Row Symmetry (`Change #2 Polish`):** `[DONE on feat/v3-dev • 3.4.2+31]`
    - [x] **Lock Global Primary Accent to Signal Red:** Keep `accentPrimary` (`#E63946` Dark / `#D62839` Light) across `+ Log`, `Mark Fill-Up`, active bottom-nav items, segmented bars, and CTAs (no global app accent switcher).
    - [x] **Bind Home Vehicle Pill, Dot & Hero Sparkline Graph to Active Vehicle Color:** Update [`HomeView`](lib/views/home/home_view.dart) so the selected vehicle pill dot & pill border AND the hero edge-to-edge sparkline (`line`, terminal dot, radial ambient glow) dynamically render in `AppTheme.resolveVehicleColor(active.colorKey)` (expanding [`SettingsView`](lib/views/settings/settings_view.dart) & [`VehicleAppBarTitle`](lib/widgets/vehicle_appbar_title.dart) with custom swatch/hex vehicle color customization persisted cleanly in `colorKey`).
    - [x] **Bind `FUEL GRADE COMPARISON` Bars to User-Customizable Fuel Preset Colors:** Fix hardcoded bar colors in `_FuelGradeComparisonBarCard` ([`CalculationsView`](lib/views/calculations/calculations_view.dart)) to read `CacheService.getFuelColorHex(name)` dynamically, add leading tappable fuel color dots + header customize trigger using a shared `FuelTypeManagerDialog` (`UploadView` + `Insights`), and support custom fuel swatch selection synced with Supabase `fuel_types`.
    - [x] **Uniform Home Cards, Matching Recent Fuel Log Card & Even Settings Row Spacing:** Enforce equal height across all 4 `MetricTile` cards in Home's `2×2` grid ([`HomeView`](lib/views/home/home_view.dart) / [`MetricTile`](lib/widgets/metric_tile.dart); use tile #4 for `MONTH SPEND`), add a full-width `_RecentFuelLogCard` directly above `_LatestServiceCard` matching its exact geometry/padding/size, and set equal vertical row height/spacing (`58dp`) across all 4 rows (`Notifications & Reminders` → `Account` → `User Guide` → `Developer Support`) inside [`SettingsView`](lib/views/settings/settings_view.dart).
    - [x] **QA & Version Gate (`v3.4.2+31`):** Bump `version.dart` + `pubspec.yaml` to `3.4.2+31`, apply DEV `010_v3_tadren_app_config_3_4_2.sql` (`qjwuajdcyrdlnjplvtsr` only), add widget tests verifying vehicle color binding on Home (`_BorderlessSparkline` + active pill while `+ Log` stays Signal Red), equal Home card & Settings row heights, and custom fuel preset color binding on `CalculationsView`, pass `dart analyze lib test` + `flutter test`, and verify DEV APK in Dark Cockpit & Swiss Light.
14. **Milestone 10.3 — Pure OLED Obsidian Borderless (`A2 Darker`), Account Profiles, Keyboard HUD, Marks & Red Reports (`v3.4.3+32`):** `[DONE on feat/v3-dev • DEV SQL Verified • Pending Device QA]`
    - [x] **Locked `A2 Darker` Pure OLED Obsidian Theme ([`app_theme.dart`](lib/theme/app_theme.dart)):** Replace grey `#151517` + `#262629` bordered cards with `#000000` canvas void, **borderless `#0E0E12` cards** (`cardBorder = Colors.transparent` in Dark / `#DCDCD8` in Swiss Light, `#17171D` elevated, `#050507` bottom bar, `#1B1B22` strictly for internal dividers/inputs), crisp White/Grey typography, **Signal Red `#E63946`** across all primary UI/`colorScheme.secondary`/`ChoiceChip`/CSV controls, and custom colors isolated to active vehicle (Home pill + graph), Fuel grade dots/bars, and Service amber timeline dots.
    - [x] **Home & Bottom Bar (`Marks`) ([`home_view.dart`](lib/views/home/home_view.dart), [`main_shell.dart`](lib/views/shell/main_shell.dart)):** Remove dropdown caret/picker modal on selected vehicle pill, increase graph-to-card spacing (`16 -> 26dp`), swap Settings gear for circular User Profile Avatar (`UserAvatarWidget` -> opens `Account & Settings`), rename `Logs` -> **`Marks`**, and increase bottom nav bar height slightly (`68–72dp` + bottom safe area).
    - [x] **Account & Settings + Profiles DB (`011`) ([`settings_view.dart`](lib/views/settings/settings_view.dart), `011_v3_user_profiles_avatars.sql`):** Remove top-right `TADREN 3.4.x` version badge, rename title to **`Account & Settings`**, add top clickable **Account Profile Card** (left circular photo, Display Name, bottom email -> Edit Name & compressed `<= 256x256` photo in `user_profiles` + Storage `avatars/{userId}.jpg`, `Save`, `Reset to Default`, `Sign Out`), consolidate bottom card to equal-height **`Notifications & Reminders`** and **`About Tadren`** (popup showing centered Sample 19A logo, version, slogan, About summary, `User Guide`, and `Developer Support`).
    - [x] **Log Fill-Up & Floating Keyboard HUD ([`upload_view.dart`](lib/views/upload/upload_view.dart), [`service_editor.dart`](lib/widgets/service_editor.dart)):** Remove top-right `×` close icon, widen/heighten `Fuel | Service`, make Row 2 (`Full/Partial` + `Fuel Card` + `Date`) full-width balanced, scale up `RATE/TRIP/EST` + `Optional` heights + ensure scrollable `Optional` with keyboard open, and add a **Live Typing HUD bar pinned above the system keyboard** for both Fuel and Service modes showing active field name + typed text.
    - [x] **Insights, Marks, Utilities, Sub-Pages (`9–12`) & Reports ([`calculations_view.dart`](lib/views/calculations/calculations_view.dart), [`logs_view.dart`](lib/views/logs/logs_view.dart), [`utilities_view.dart`](lib/views/utilities/utilities_view.dart), [`reports_view.dart`](lib/views/utilities/reports_view.dart)):** Raise `Fuel | Service` & `All | Fuel | Service` heights (`38–40dp`); remove Insights `Colors` button, change telemetry green/amber figures to White, and trend pill to Grey; fix `Marks` `Service -> Fuel -> All` toggle race bug, remove `PDF` AppBar trigger, render dynamic Fuel-type / Service-yellow timeline dots, render grey mileage labels, and always show `Fuel Type` beside liters even when station is entered; unify Utilities, `FuelCardsView`, `PollutionCertificateView`, `InsuranceView`, `VehicleFcView`, and `ReportsView` (`ChoiceChip` + CSV) under borderless Obsidian + Signal Red + White metrics (keeping amber strictly on active expiry warnings).
    - [x] **SQL (`011`) & QA (`v3.4.3+32`):** Apply DEV migration `011_v3_user_profiles_avatars.sql` (`user_profiles` table + `avatars` Storage bucket + `app_config` `3.4.3+32`), update `version.dart` + `pubspec.yaml`, add widget/unit coverage for `Marks` filter transition bug, borderless Obsidian theme tokens, Home avatar/spacing, and profile reset behavior, pass `dart analyze lib test` + `flutter test`, and verify DEV APK in Dark Obsidian & Swiss Light.
15. **Milestone 10.4 — Creative Signal-Red Tachometer Pull-to-Refresh (`R1` • `v3.4.4+33`):** `[DONE on feat/v3-dev • DEV SQL Verified • Pending Device QA]`
    - [x] **Build Pure-Flutter `TadrenRefreshIndicator` (`lib/widgets/tadren_refresh_indicator.dart`):** Implement custom `NotificationListener<ScrollNotification>` + `CustomPainter` (`_TachometerRefreshPainter`) with zero extra dependencies, supporting both Android `OverscrollNotification` (`ClampingScrollPhysics`) and negative overscroll (`BouncingScrollPhysics`), one-shot threshold haptic (`HapticFeedback.mediumImpact()`), `PULL RPM` -> `RELEASE` -> redline `SYNCING` needle sweep, and smooth collapse on completion across Dark Obsidian (`#000000`/`#E63946`) and Swiss Light (`#F4F4F0`/`#D62839`).
    - [x] **Replace Stock `RefreshIndicator` Across All 8 Views:** Swap `RefreshIndicator` cleanly inside [`home_view.dart`](lib/views/home/home_view.dart), [`calculations_view.dart`](lib/views/calculations/calculations_view.dart), [`logs_view.dart`](lib/views/logs/logs_view.dart), [`utilities_view.dart`](lib/views/utilities/utilities_view.dart), [`fuel_cards_view.dart`](lib/views/utilities/fuel_cards_view.dart), [`insurance_view.dart`](lib/views/utilities/insurance_view.dart), [`pollution_certificate_view.dart`](lib/views/utilities/pollution_certificate_view.dart), and [`vehicle_fc_view.dart`](lib/views/utilities/vehicle_fc_view.dart).
    - [x] **QA & Version Gate (`v3.4.4+33`):** Bump `version.dart` + `pubspec.yaml` to `3.4.4+33`, add widget tests for `TadrenRefreshIndicator` (pull arc progression, threshold haptic/trigger, redline `SYNCING` state, Dark/Swiss Light rendering), run `dart analyze lib test` + `flutter test`, and verify DEV APK build.
16. **Milestone 10.5 — Post-Test Bug-Fix & Polish Batch (`v3.4.5+34`):** `[DONE on feat/v3-dev • DEV SQL 013 + 011 Verified • OpenCode Re-Test Ready]`
    - [x] **BUG-02 — Retired Fuel & Service Type Persistence:** Stopped [`syncFuelTypesWithCloudAndLogs`](lib/providers/garage_provider.dart#L1131-L1289) & [`syncServiceTypesWithCloudAndLogs`](lib/providers/garage_provider.dart#L1301-L1372) from re-inserting deleted types from past logs on refresh, preserved retired `log.fuelType` inside [`LogsView._showEditDialog`](lib/views/logs/logs_view.dart#L211-L320), added history-aware delete confirmation prompts, and prevented [`updateCloudFuelTypeColor`](lib/services/supabase_service.dart#L657-L685) from re-creating active `fuel_types` rows when recoloring retired grades in `Insights`.
    - [x] **UI-01 — Floating Capsule Bottom Navigation Bar ([`main_shell.dart`](lib/views/shell/main_shell.dart)):** Replaced full-width docked bottom bar with a detached `64dp` floating capsule (`#18191E` Dark / `#FFFFFF` Light capsule, `borderRadius: 34`), **keeping existing `_NavItem` Phosphor icons + labels + `+ Log` pill with NO oval highlight box** (selected tab turns Signal Red `c.accentPrimary`), `extendBody: true` + `100dp + viewPadding.bottom` scroll clearance across the 4 shell tabs.
    - [x] **BUG-03 — Fix Two-Column Date Clipping (`P0-09` · [`compact_date_field.dart`](lib/widgets/compact_date_field.dart), [`insurance_view.dart`](lib/views/utilities/insurance_view.dart), [`service_editor.dart`](lib/widgets/service_editor.dart)):** Prevented `"YYYY-MM-DD"` dates from clipping in narrow side-by-side `Valid From` / `Valid To` and Service date fields on `360dp` screens (`1.0×` and `1.3×`).
    - [x] **UI-02 — Fix PUC Title & Label Truncation (`P1-11` · [`pollution_certificate_view.dart`](lib/views/utilities/pollution_certificate_view.dart#L179-L267)):** Replaced truncated AppBar `'Pollution Certificate'` and `'PUC Expiry Date (YYYY-MM-DD)'` with `'PUC Certificate'` and `'PUC Expiry Date'`.
    - [x] **UI-03 — Swiss Light & Input Border Contrast (`P0-08` · [`app_theme.dart`](lib/theme/app_theme.dart#L47-L85)):** Updated Swiss Light `costAmber` (`#8A5200` `5.79:1`) & `textMuted` (`#6B6B70` `4.81:1`) and added dedicated `inputBorder` (`#85857F` Light / `#6A6A76` Dark in `InputDecorationTheme`, keeping Dark `#0E0E12` cards borderless).
    - [x] **FEAT-01 — Driving Licence Tracker ([`utilities_view.dart`](lib/views/utilities/utilities_view.dart), [`driving_licence_view.dart`](lib/views/utilities/driving_licence_view.dart), [`013_v3_driving_licences.sql`](supabase_migrations/013_v3_driving_licences.sql)):** Added user-scoped (vehicle-independent) **Driving Licence** CRUD tracker + offline cache + 30-day expiry reminders inside `UtilitiesView`.
    - [x] **TELEM-01 — Firebase Crashlytics & Feature Analytics (`firebase_core`, `firebase_crashlytics`, `firebase_analytics`):** Added isolated DEV/PROD Firebase telemetry ([`telemetry_service.dart`](lib/services/telemetry_service.dart) + fatal crash handlers + privacy-safe feature events + Gradle plugins + DEV/PROD `google-services.json` + [`PRIVACY_POLICY.md`](PRIVACY_POLICY.md)).
    - [x] **DEV SQL (`013`) & OpenCode Re-Test Gate (`v3.4.5+34`):** Executed & verified `013_v3_driving_licences.sql` (plus `011` `user_profiles`/`avatars` & `app_config` `3.4.5+34`) on DEV Supabase (`qjwuajdcyrdlnjplvtsr`), bumped `version.dart` + `pubspec.yaml` to `3.4.5+34`, passed `dart analyze lib test` + `79/79` `flutter test` cases, built `--flavor dev` APK, and pushed `feat/v3-dev`.
17. **Milestone 11 — Commercial Utilities & Trips Accounting (`v3.5.0+35`):** `[DONE on feat/v3-dev • DEV SQL 014 Verified • 93/93 Tests Passed • DEV APK Built]`
    - [x] **FEAT-02 — Commercial Utilities ([`utilities_view.dart`](lib/views/utilities/utilities_view.dart), [`road_tax_view.dart`](lib/views/utilities/road_tax_view.dart), [`permits_view.dart`](lib/views/utilities/permits_view.dart), [`vehicle_permit.dart`](lib/models/vehicle_permit.dart)):** Added vehicle-scoped **Road Tax (Commercial)** (single entry on `vehicles` with 30-day alerts) and **Permits (Commercial)** (`public.vehicle_permits` with `National | State | Temporary Trip Permit` quick chips and `<15d -> 5d` vs `>=15d -> 15d` alerts) plus `RoadTaxDue`/`PermitDue` notifications.
    - [x] **FEAT-03 — Trips Accounting ([`trip.dart`](lib/models/trip.dart), [`trip_item.dart`](lib/models/trip_item.dart), [`trip_cost_calculator.dart`](lib/services/trip_cost_calculator.dart), [`trips_upload_body.dart`](lib/views/upload/trips_upload_body.dart), [`trip_detail_sheet.dart`](lib/views/logs/trip_detail_sheet.dart), [`trips_insights_body.dart`](lib/views/calculations/trips_insights_body.dart)):** Upgraded `+ Log` & `Insights` to `Fuel | Service | Trips` and `Marks` to `All | Fuel | Service | Trips` (`CockpitSegmentedBar`), implemented open/closed round-trip builder with 1-trip Fuel/Service uniqueness, closed-run mileage overlap vs open-tank estimated used fuel calculation + manual override, `Marks` detail/reopen/edit sheet, and `Insights -> Trips` KPIs + `fl_chart` expense mix (zero pump/odometer photos).
    - [x] **DEV SQL (`014`), Tests (`93/93`), Analyzer & DEV APK (`v3.5.0+35`):** Applied `014_v3_commercial_docs_trips.sql` to DEV Supabase (`qjwuajdcyrdlnjplvtsr`), bumped `version.dart` + `pubspec.yaml` to `3.5.0+35`, added `test/milestone11_test.dart`, passed `dart analyze lib test` (`No issues found!`) + `93/93` `flutter test`, and built `app-dev-release.apk`.
18. **Milestone 12 — Production Cutover, UX Review Batch, Guest Removal, PROD Key Isolation & Store Media (`v3.5.1+36`):** `[DONE on feat/v3-dev & main • PROD SQL 001–015 Verified • 106/106 Tests Passed • Signed AAB Built]`
    - [x] **Gate 1 & Gate 2 Passed:** Google Play Production approved (`v2.17.3+24`, `2026-12-11`); all DEV & post-publish features (`UX-12.1`..`12.4`, `PROD-01/02`, `MEDIA-01`) implemented and verified (`dart analyze lib test`: `No issues found!`, `106/106` tests passing, DEV APK verified).
    - [x] **PROD Backup & SQL Cutover (`001`–`015`):** Exported fresh pre-cutover PROD Supabase (`hjprefmnofrqyjocihto`) backup to `FuelLogger-Backups\pre_v3_5_1_prod\prod_backup_hjprefmnofrqyjocihto.json`, applied `001`–`015` idempotently onto PROD (`min_supported_build = 24`, `3.5.1+36`, `avatars` bucket & RLS verified).
    - [x] **Signed PROD `.aab`, Archive & Git Cutover:** Built signed obfuscated PROD `.aab` (`3.5.1+36`), archived `.aab` + `mapping.txt` + `symbols/` + keystore + docs to `FuelLogger-Backups\v3.5.1-build36\`, merged `feat/v3-dev` $\rightarrow$ `main`, tagged `v3.5.1-build36`, and pushed to `origin` *(Section 6 Paid Chat on `feat/pro-billing` remains separate)*.

---

## 8. Post-Publish Changes Queue (`Tadren` Track — Execute After Play Production Approval)

### Change #1 — Brand, Metadata & Logo Rebrand (`Fuel Logger` $\rightarrow$ `Tadren` • Sample 19A) `[APPROVED & LOCKED — 2026-12-03]`

> [!IMPORTANT]
> **Timing & Protection Rule:** Current Play Store Closed Testing (`Version - 2.17.3 (Build 24)` on `main`, started `2026-11-24`) MUST remain **100% untouched** under `"Fuel Logger"` until Google Play approves Production access. Do **NOT** copy staged Tadren assets over live `assets/` / `android/res/` or change the Play listing early.

#### 8.1 Approved Brand Identity & Google Play Store Metadata
| Field | Final Approved Value | Notes / Implementation Target |
| :--- | :--- | :--- |
| **Home Screen Label (PROD)** | `Tadren` | Clean 6-char launcher label — [`android/app/build.gradle.kts`](android/app/build.gradle.kts), [`android/app/src/main/res/values/strings.xml`](android/app/src/main/res/values/strings.xml), [`lib/config/env_prod.dart`](lib/config/env_prod.dart) |
| **Home Screen Label (DEV)** | `Tadren (DEV)` | DEV flavor override — [`android/app/build.gradle.kts`](android/app/build.gradle.kts), [`lib/config/env_dev.dart`](lib/config/env_dev.dart) |
| **Play Store Title Tag** | `Tadren: Bike, Car & Fleet Log` | **29 / 30 chars** — Update in Play Console after Production approval |
| **Brand Slogan** | `Every run leaves a mark.` | Login screen (replacing `"Mileage Tracker"`), `UserGuideSheet`, [`assets/splash.png`](store_assets/tadren_rebrand_assets/assets/splash.png), & Play Store banners |
| **Short Description** | `Track real mileage, fuel costs, and vehicle care for bikes, cars & fleets.` | **74 / 80 chars** — Update in Play Console |
| **Primary Category** | `Auto & Vehicles` | Google Play Store Console category |
| **Play Console Tags** | `Auto & Vehicles`, `Productivity`, `Tools`, `Finance` | Pick closest matching predefined tags in Play Console (max 5 system tags allowed; `Auto & Vehicles` is primary category) |
| **Handles & Domain** | `@tadren.app` / `tadren.app` | **External Action:** Register domain (`.app` enforces HTTPS), social handle, HTTPS Privacy URL, & `support@tadren.app` before switching away from `arunbaalajiabs@gmail.com` |

#### 8.2 Locked Logo Specification — **Sample 19A ("4-in-1 Track/Road/Fuel/Wrench T")**
- **Palette:** Matte Carbon `#121212` background (`ic_launcher_background`), Crisp Off-White `#F5F5F3` geometric letterform, and **Signal Red `#E63946`** solid filled fuel droplet (zero drop shadows, zero glossy gradients, zero reflection highlights inside the drop).
- **Shape Architecture:**
  - **Top Left / Crossbar (`Tyre Mark + Road Rails`):** Smooth curved upper-left nose, twin parallel horizontal speed rails separated by a crisp center gap, sliced by **two perfectly straight, unbroken collinear diagonal stripes (`//`)** across both rails cleanly without jogging at the horizontal channel.
  - **Top Right (`Fuel`):** Tailored C-cradle pocket embracing a **100% solid Signal Red (`#E63946`) fuel droplet** aligned with the crossbar height (`Sample 19A`).
  - **Stem & Foot (`Road + Maintenance`):** Tapered italic highway lane stem centered with 3 clean dashed road stripes flowing seamlessly into an open-end hexagonal mechanic wrench jaw.
- **Legibility & Adaptive Icon Verification:** Scaled strictly within the `66dp / 108dp` Android Adaptive Icon radial safe circle (`max_r <= 28.5%` canvas) and verified crisp down to `48×48 px` across Pixel Circle, Samsung Squircle, and dark banners.

#### 8.3 Pre-Generated Staged Image Assets (`store_assets/tadren_rebrand_assets/`)
All 28 production-ready image & Android XML assets for **Sample 19A** are already generated and staged inside [`store_assets/tadren_rebrand_assets/`](store_assets/tadren_rebrand_assets/) *(excluded from live `pubspec.yaml` APK bundle until Milestone 9 executes)*:
- **Flutter `assets/` drop-in replacements** ([`store_assets/tadren_rebrand_assets/assets/`](store_assets/tadren_rebrand_assets/assets/)):
  - `logo.png` (`512×512` squircle RGBA for [`lib/views/auth/login_view.dart`](lib/views/auth/login_view.dart))
  - `icon.png` (`512×512` squircle RGBA)
  - `adaptive-icon.png` (`512×512` transparent-background foreground RGBA)
  - `splash.png` (`1024×1024` Matte Carbon splash w/ **Sample 19A**, **`TADREN`**, and **`Every run leaves a mark.`**)
- **Android `android/app/src/main/res/` drop-in replacements** ([`store_assets/tadren_rebrand_assets/android_res/`](store_assets/tadren_rebrand_assets/android_res/)):
  - `mipmap-anydpi-v26/ic_launcher.xml` & `ic_launcher_round.xml` (true Android Adaptive Icon declarations)
  - `values/colors.xml` (`<color name="ic_launcher_background">#121212</color>`)
  - `drawable-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher_foreground.png` (`108 / 162 / 216 / 324 / 432 px` transparent RGBA foreground)
  - `drawable/launch_background.xml` & `drawable-v21/launch_background.xml` (`#121212` launch window + centered `@drawable/ic_launcher_foreground`)
  - Legacy `mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png` & `ic_launcher_round.png` (`48 / 72 / 96 / 144 / 192 px`)
- **Play Store & Brand Masters** ([`store_assets/tadren_rebrand_assets/store_assets/`](store_assets/tadren_rebrand_assets/store_assets/)):
  - `icon_512.png` (`512×512` full-bleed square Matte Carbon `#121212` Play Console Store Icon)
  - `feature_graphic_1024x500.png` (`1024×500` flat editorial Play Store banner featuring Sample 19A + `Tadren` + `Every run leaves a mark.` + padded badges)
  - `master_1024_fullbleed.png` & `master_1024_transparent_foreground.png` (`1024×1024` social/web masters)

#### 8.4 Do-Not-Change / Backwards-Compatibility Invariants (Ignored Impossible Changes)
1. **Keep Android Package IDs Locked:** Retain `namespace = "com.fuellogger.app"` and `applicationId = "com.fuellogger.app"` (`com.fuellogger.app.dev` on DEV) in [`android/app/build.gradle.kts`](android/app/build.gradle.kts) & [`AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml) so existing Play Store listing continuity, closed testing history, upgrade delivery, Google OAuth SHA-1 Android clients, and Play links in [`lib/models/app_update_config.dart`](lib/models/app_update_config.dart) / [`lib/widgets/update_dialog.dart`](lib/widgets/update_dialog.dart) do **not** break.
2. **Keep Legacy Auth Deep-Link Schemes:** Retain `fuellogger://`, `com.fuellogger.app://`, and `com.fuellogger.app.dev://` in [`AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml) and [`lib/services/supabase_service.dart`](lib/services/supabase_service.dart) (`tadren://auth` may optionally be *added alongside* later, never replacing active schemes).
3. **Keep Internal DB & Cache Identifiers:** Never rename Supabase table/column names, SQL migrations, or `SharedPreferences` keys (`FuelLoggerApp` class/internal `fuel_logger` pubspec identifier optional/non-breaking).

#### 8.5 Milestone 9 Implementation Checklist (For DEV Chat Post-Publish)
1. **Copy Staged Assets:** Copy all files from [`store_assets/tadren_rebrand_assets/assets/`](store_assets/tadren_rebrand_assets/assets/) $\rightarrow$ `assets/`, [`store_assets/tadren_rebrand_assets/android_res/`](store_assets/tadren_rebrand_assets/android_res/) $\rightarrow$ `android/app/src/main/res/`, and `icon_512.png` + `feature_graphic_1024x500.png` $\rightarrow$ `store_assets/` (also update [`store_assets/make_screenshots.py`](store_assets/make_screenshots.py) & screenshots for v3 UI + Tadren branding).
2. **Android & App Config Strings:**
   - Update [`android/app/build.gradle.kts`](android/app/build.gradle.kts) (`"Tadren (DEV)"` / `"Tadren"`), [`android/app/src/main/res/values/strings.xml`](android/app/src/main/res/values/strings.xml) (`Tadren`), [`lib/config/env_dev.dart`](lib/config/env_dev.dart), and [`lib/config/env_prod.dart`](lib/config/env_prod.dart).
   - Update [`lib/config/version.dart`](lib/config/version.dart): `display` / `fullDisplay` $\rightarrow$ `"Tadren - $appVersion ($buildNumber)"`.
3. **In-App Brand UI, Services & Legal Copy:**
   - [`lib/views/auth/login_view.dart`](lib/views/auth/login_view.dart): Title `"Tadren"`, subtitle `"Every run leaves a mark."` (replacing `"Mileage Tracker"`), CTA `"New to Tadren? Create account"`, welcome snackbars (`"Welcome to Tadren!"`, `"Email verified! Welcome to Tadren."`).
   - [`lib/views/settings/settings_view.dart`](lib/views/settings/settings_view.dart): Sign-out confirmation `"Are you sure you want to sign out of Tadren?"`, support subject `"Tadren: Support & Feedback"` (keep `arunbaalajiabs@gmail.com` until `tadren.app` mailbox is live).
   - [`lib/views/settings/user_guide_sheet.dart`](lib/views/settings/user_guide_sheet.dart): Replace `"Fuel Logger"` references with `"Tadren"`.
   - [`lib/services/notification_service.dart`](lib/services/notification_service.dart): Channel description (`"Mileage milestones, seasonal wishes, and Tadren announcements."`), welcome title (`"Welcome to Tadren"`), milestone body (`"in Tadren"`).
   - [`lib/services/report_service.dart`](lib/services/report_service.dart): PDF document title/author/header/footer $\rightarrow$ `"Tadren Report - $vehicleName"`, `"Tadren"`, `"Tadren Report"`, `"Generated by Tadren"`.
   - [`lib/services/csv_service.dart`](lib/services/csv_service.dart) comments, [`lib/providers/auth_provider.dart`](lib/providers/auth_provider.dart) / [`lib/services/supabase_service.dart`](lib/services/supabase_service.dart) local fallback guest label (`guest@fuellogger.app` $\rightarrow$ `guest@tadren.app` if desired), and [`PRIVACY_POLICY.md`](PRIVACY_POLICY.md) (`Fuel Logger` $\rightarrow$ `Tadren`).
4. **External Updates (Developer / Owner):** Update Supabase Auth email templates & site display name (`Fuel Logger` $\rightarrow$ `Tadren`) in DEV & PROD Supabase Dashboards; update Play Console Store Listing (`Tadren: Bike, Car & Fleet Log`, Short/Full Description, Category `Auto & Vehicles`, Tags, `icon_512.png`, `feature_graphic_1024x500.png`, screenshots) post-Production approval.

---

### Change #2 — Handcrafted Cockpit UI/UX Overhaul (Milestone 10) `[APPROVED & LOCKED — 2026-12-03]`

#### 8.6 Locked Visual & Token System ([`lib/theme/app_theme.dart`](lib/theme/app_theme.dart))
- **Dark Mode — Cockpit (Option A: Matte Hardware + Restrained Data Tints):**
  - `canvasBg`: `#0B0B0C` (deep matte cockpit void)
  - `surfaceCard`: `#151517` with mandatory **`1px` `#262629` crisp border** (`elevation: 0`, no navy tint or drop shadows)
  - `surfaceElevated`: `#1C1C1F` · `navBarBg`: `#101012` (`1px #262629` top hairline)
  - `textPrimary`: `#F4F4F2` · `textSecondary`: `#B2B2B6` · `textMuted`: `#8A8A8E`
  - `accentPrimary`: **`#E63946`** (Signal / Racing Red, aligned 1:1 with Sample 19A — `+ Log` CTA, active pills/tabs, trend curve, critical alerts)
  - **Restrained Telemetry Tints:** `#3DDC84` (mileage gain / healthy Fuel Card balance), `#FFB020` (Service Due warning / partial indicator / due soon), `#F4F4F2` (neutral odometer / distance)
- **Light Mode — Swiss Light (Option C):**
  - `canvasBg`: `#F4F4F0` (archival warm paper) · `surfaceCard`: `#FFFFFF` (`1px #DCDCD8` crisp hairline border, `elevation: 0`) · `surfaceElevated`: `#EAEAE4`
  - `textPrimary`: `#121212` · `textSecondary`: `#4E4E52` · `textMuted`: `#747478`
  - `accentPrimary`: **`#D62839`** · Restrained tints: `#0E8A4D` (healthy), `#B26A00` (warning)
  - **System Mode:** Automatically follows Android Light/Dark setting (`ThemeMode.system`).
- **Offline Typography & Font Alignment ([`pubspec.yaml`](pubspec.yaml)):**
  - **Headings & UI Copy:** Pre-bundled `Space Grotesk` `.ttf` in `assets/fonts/` (`Plus Jakarta Sans` optional for multi-line copy); uppercase `10.5–11px` with wide letter spacing (`+1.25`) for instrument micro-labels (`AVG MILEAGE`, `LAST TANK`, `COST / KM`, `SERVICE DUE`).
  - **All Numbers:** Pre-bundled `JetBrains Mono` `.ttf` in `assets/fonts/` paired with `FontFeature.tabularFigures()` via shared `AppTextStyles.mono(...)` helper for KPI readouts, `km/L`, odometer digits, `₹` values, trend axes, and custom keypad keys (works 100% offline).
- **Iconography Package:** Replace default Material rounded icons across nav, `AppTheme.vehicleIcons`, dashboards, forms, and utilities with Phosphor icons (`phosphoricons_flutter: ^1.1.1` recommended Dart 3.x safe wrapper exposing `PhosphorIconsRegular` / `PhosphorIconsBold` / `PhosphorIconsFill`; bold active / regular inactive).

#### 8.7 Locked Screen-by-Screen UX Blueprint ([`tadren_ui_samples.md`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/tadren_ui_samples.md))
1. **Onboarding & Sign-In (`LoginView` — Minimalist 1A Approved):**
   - Matte `#0B0B0C` stage featuring faint cropped `TAD / REN` typographic watermark + 2 subtle skewed diagonal track lines.
   - Clean lockup: **Sample 19A icon + `Tadren` + `BIKE • CAR • FLEET`** + bold **`Every run leaves a mark.`** display headline.
   - **Zero descriptive paragraph text, zero feature pills (`5S LOGGING / OFFLINE FIRST / ZERO ADS`), and zero version footer on onboarding** *(version string stays in Settings & Developer Support)*.
   - **Action Stack:** Cream (`#F4F4F0`) **`Continue with Google`** pill, Cream **`Continue with Email`** pill (opens clean Email Sign-In / Forgot Password modal sheet), dark hairline (`#151517` + `1px #262629`) **`Continue as Guest (Offline)`** pill, and red **`Create account`** trigger at bottom (opens Email Account Creation sheet).
2. **Hero Cockpit Dashboard ([`lib/views/home/home_view.dart`](lib/views/home/home_view.dart)):**
   - Compact header with Sample 19A badge + `Tadren` + notification unread dot + Settings gear.
   - Replace heavy gradient [`VehicleBanner`](lib/widgets/vehicle_banner.dart) box with horizontally scrollable **1-tap vehicle switcher pills** (`[● Interceptor 350 ▾]` · `[City ZX]` · `[Van]`), preserving vehicle `colorKey` dot and `iconKey` icon.
   - Borderless **`44px JetBrains Mono` Mileage Hero** directly on canvas (`AVG MILEAGE` + `ODO` micro header + `LAST` mileage + `COST/KM` readout) followed by an **edge-to-edge minimal sparkline curve** (`fl_chart` / `CustomPainter`) with Racing Red `#E63946` terminal dot and horizontal average baseline (`AVG` placed cleanly left of curve).
   - Tight **2×2 hairline instrument grid** (`DISTANCE DRIVEN`, `FUEL CARD LIMIT` w/ `2px` balance progress bar, `SERVICE DUE` `km | days` + LED indicator, `LAST FILL-UP`) + structured **Latest Service** list row cleanly below.
3. **One-Handed 5-Second Fill-Up Sheet ([`lib/views/upload/upload_view.dart`](lib/views/upload/upload_view.dart)):**
   - Tapping `+ Log` in [`MainShell`](lib/views/shell/main_shell.dart) launches a tall (`~90%` height) draggable modal bottom sheet optimized for one-handed fuel-station entry:
     - Top bar: `[Vehicle ▾]` switcher, `[Fuel | Service]` switch, `[Full Tank | Partial]` toggle, optional `[Fuel Card ▾]`, `[Date]` selector.
     - **1-tap horizontal Fuel Grade chips** (`● Standard Petrol`, `● XP95`, + gear chip launching Manage Fuel Types dialog).
     - **3 Digital Readout Fields (`COST ₹`, `LITRES L`, `ODOMETER km`)** featuring `PREV ODO` hint + live trip/rate telemetry bar (`₹/L` • `+Trip km` • `Est. km/L`).
     - Collapsible **`Optional: Station, Density, Remark (#N)`** accordion keeping optional inputs out of the critical path.
     - **Custom Thumb-Zone Numeric Pad (`1–9`, `.`, `0`, `⌫`)** with hairline keys, haptic taps, `⌨` system-keyboard fallback button, and **`Mark Fill-Up`** `#E63946` primary CTA (shared seamlessly with Service Mode for `Cost` & `Odometer`).
4. **Resale & Fleet Timeline ([`lib/views/logs/logs_view.dart`](lib/views/logs/logs_view.dart) & [`lib/services/report_service.dart`](lib/services/report_service.dart)):**
   - Tab name in bottom nav stays **`Logs`** *(replacing mockup placeholder `"Marks"`; can be switched between `Logs`/`History`/`Logbook` in 1 constant)*.
   - **3-way hairline filter (`All | Fuel | Service`)** rendering entries on a chronological **left vertical timeline rail (`1px #262629` + color-coded event nodes)** grouped by month (`NOVEMBER 2026` · total `km` & `₹` summary) to visualize *"Every run leaves a mark"*.
   - AppBar right **Export (`PDF`)** button links straight to [`ReportsView`](lib/views/utilities/reports_view.dart) for generating clean Tadren Resale/Fleet PDF & CSV summaries.
5. **Supporting Cockpit Screens (`CalculationsView`, `UtilitiesView`, `SettingsView`, `MainShell`):**
   - [`MainShell`](lib/views/shell/main_shell.dart): Matte `#101012` / `#FFFFFF` bottom nav (`1px` top hairline, Phosphor icons, `#E63946` center `+ Log` button, retaining existing `PopScope` exit guard).
   - [`CalculationsView`](lib/views/calculations/calculations_view.dart): `1px` divided hairline telemetry spec table + horizontal Fuel/Service breakdown bars.
   - [`UtilitiesView`](lib/views/utilities/utilities_view.dart): Top matte-carbon Primary Fuel Card gauge wallet strip + 5 hairline Glovebox rows with live status LED text.
   - [`SettingsView`](lib/views/settings/settings_view.dart): Preserves exact 6-card order with visual **Cockpit / Swiss Light / System** Theme Mode picker and dot/icon vehicle customization.

#### 8.8 Exact Mockup-Parity Audit & Fix Checklist (Milestone 10.1 • `v3.4.1+30`)
*(Full pixel-by-pixel comparison table vs `3.4.0+29` screenshots documented in [`ui_parity_fix_plan.md`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/ui_parity_fix_plan.md). Approved visual sheets: [`tadren_ui_onboarding_final.png`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/tadren_ui_onboarding_final.png), [`tadren_ui_sheet1_cockpit_core.png`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/tadren_ui_sheet1_cockpit_core.png), [`tadren_ui_sheet2_themes_palettes.png`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/tadren_ui_sheet2_themes_palettes.png), [`tadren_ui_sheet3_secondary_screens.png`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/tadren_ui_sheet3_secondary_screens.png).)*

1. **Global Theme & Bottom Nav Chrome ([`app_theme.dart`](lib/theme/app_theme.dart), [`main_shell.dart`](lib/views/shell/main_shell.dart), [`mode_toggle_bar.dart`](lib/widgets/mode_toggle_bar.dart)):**
   - Strictly limit semantic color usage to Option A: `#F4F4F2` / `#8A8A8E` for neutral metrics/labels, `#3DDC84` (`#0E8A4D` light) strictly for efficiency & healthy balances, `#FFB020` (`#B26A00` light) strictly for Service/Partial/soon-due warnings, `#E63946` (`#D62839` light) strictly for primary CTAs, hero trend, active tabs/pills, and overdue alerts (eliminate blue/multi-color KPI cells & icon boxes).
   - Remove the capsule background container behind active bottom-nav tabs (`_NavItem`), switch `Logs` tab icon to `PhosphorIconsRegular/Bold.listBullets`, and reduce `CockpitSegmentedBar` height to `34–36px` (`text-only` on `Logs` and `Insights`).
2. **Onboarding (`LoginView`):** Top breathing space + `TAD / REN` watermark behind logo, Racing Red `BIKE • CAR • FLEET` kicker, `StadiumBorder()` pill buttons, 4-color Google `'G'` `CustomPainter`, and readable `Continue as Guest (Offline)` pill with user icon.
3. **Home (`HomeView` & `MetricTile`):** Fix **`ODD` $\rightarrow$ `ODO`**, show `ODO` top-right + stack `LAST` & `COST/KM` cleanly opposite `44px` hero figure, bleed sparkline edge-to-edge w/ left `AVG` label, show vehicle icons in pills, use muted corner icons + `#runId` on `Last Fill-Up`, and compact `LATEST SERVICE` row (`4,757 KM • 29 NOV • NEXT ...`).
4. **One-Handed Fill-Up Sheet (`UploadView`):** Combine `[Vehicle ▾] + [Fuel | Service] + ×` on Row 1, place `[Full Tank | Partial]` (subtle dark pill + green border) + inline `[Fuel Card ▾]` popup chip + `[Date]` on Row 2, compact readout tiles & live bar, remove the `ACTIVE:` keypad bar, and pin Keypad + `[⌨] [✓ Mark Fill-Up]` visibly with zero scroll required at `360×780+` viewport height.
5. **Timeline, Insights, Utilities & Settings (`LogsView`, `ServiceLogCard`, `CalculationsView`, `MileageTrendCard`, `UtilitiesView`, `SettingsView`):**
   - **Logs:** Compact 2-row hairline Fuel & amber-bordered Service cards (no green/amber/blue pill/rainbow stat columns), month header w/ total `km • ₹`.
   - **Insights:** Uppercase headers, monochrome + green spec grid, dot-free Racing Red `MileageTrendCard` (dot only on latest sample), clean horizontal grade bars.
   - **Utilities:** Flat `1px #262629` carbon Fuel Card wallet (`ACTIVE • RESET Nth` top-right, balance `₹` right-aligned across from card name, `USED` vs `LIMIT / MO` footer) + bare-icon 2-line Glovebox rows with right-aligned mono status badge + chevron (`2 CARDS >`, `177d OK >`, `SET NOW >`).
   - **Settings:** Inline `TADREN 3.4.1` AppBar tag, `THEME MODE` hardware tiles (`Cockpit | Swiss Light | System`), compact `VEHICLE CUSTOMIZATION` with `+ Add Vehicle` modal trigger, inline vehicle selector + rename/delete icons, auto-saving color dots & bare vehicle icons (no redundant large Save/Add/Delete card blocks), and ONE hairline-divided settings card (`Notifications & Reminders`, `Account`, `User Guide`, `Developer Support` w/ `Tadren - 3.4.1 (30)`).
6. **Secondary Sub-Pages, Modals, Dialogs & Alternate Tabs ([`Section 3B`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/ui_parity_fix_plan.md#L164)):**
   - Remove legacy gradient [`VehicleBanner`](lib/widgets/vehicle_banner.dart) from [`PollutionCertificateView`](lib/views/utilities/pollution_certificate_view.dart); flatten `18–24px` rounded banners/cards and strip `distanceBlue` (`#4EA8DE`) / `#AB47BC` / boxed icon badges across [`FuelCardsView`](lib/views/utilities/fuel_cards_view.dart), `PollutionCertificateView`, [`InsuranceView`](lib/views/utilities/insurance_view.dart), [`VehicleFcView`](lib/views/utilities/vehicle_fc_view.dart), [`ReportsView`](lib/views/utilities/reports_view.dart), [`NotificationsView`](lib/views/notifications/notifications_view.dart), [`UserGuideSheet`](lib/views/settings/user_guide_sheet.dart), [`CsvImportSheet`](lib/views/logs/csv_import_sheet.dart), [`UpdateDialog`](lib/widgets/update_dialog.dart), [`VehicleAppBarTitle`](lib/widgets/vehicle_appbar_title.dart) picker sheet, `EmailAuthSheet`, [`ServiceFormBody`](lib/widgets/service_editor.dart), and `_ServiceInsightsSection`.
7. **Swiss Light QA:** Verify every updated screen, sub-page, and modal in **both** `ThemeMode.dark` (`Cockpit`) and `ThemeMode.light` (`Swiss Light`) on device alongside `dart analyze lib test` + `flutter test` (`v3.4.1+30`) before any PROD promotion.

#### 8.9 Locked Signal Red Accent, Home Vehicle Graph, Fuel Grade Color & Layout Symmetry (Milestone 10.2 • `v3.4.2+31`)
*(Detailed spec documented in Section 6 of [`ui_parity_fix_plan.md`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/ui_parity_fix_plan.md#L231). Approved reference sample board: [`tadren_m10_2_samples_1796314545984.jpg`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/tadren_m10_2_samples_1796314545984.jpg).)*

1. **Global Primary Accent Locked to Signal Red (`#E63946` Dark / `#D62839` Light):** Retain Signal Red across all app-wide primary chrome (`+ Log`, `Mark Fill-Up`, active bottom-nav items, segmented bars, input focus rings, `See all >`, `Create account`) — no Settings app-accent switcher.
2. **Home Screen Active Vehicle Dot, Selected Pill & Hero Sparkline Follow User Vehicle Color ([`home_view.dart`](lib/views/home/home_view.dart), [`app_theme.dart`](lib/theme/app_theme.dart), [`settings_view.dart`](lib/views/settings/settings_view.dart)):**
   - Add `AppTheme.resolveVehicleColor(String colorKey, {Color? fallback})` supporting both named presets (`red`, `blue`, `purple`, `green`, `orange`, `cyan` + curated additions) and `#RRGGBB` custom hex values saved in `Vehicle.colorKey` *(zero SQL migration needed)*.
   - Update `_VehiclePillStrip` so ONLY the selected vehicle pill displays the user's chosen `vColor` on both its circular indicator dot **and** pill outline border (`unselected` pills stay matte `#151517` + `1px #262629`).
   - Update `_HeroTelemetrySection` & `_BorderlessSparkline` so the Home curve line, terminal dot, and Precision Cockpit radial glow underneath dynamically render in `vColor`.
   - Expand `SettingsView` -> `VEHICLE CUSTOMIZATION` color dots with curated hardware swatches + `+` custom color picker chip (plus quick palette shortcut inside `VehiclePickerSheet`).
3. **Uniform Home Card Heights & Matching `RECENT FUEL LOG` Card ([`home_view.dart`](lib/views/home/home_view.dart), [`metric_tile.dart`](lib/widgets/metric_tile.dart)):**
   - Enforce equal vertical height (`IntrinsicHeight` + uniform `minHeight: 102`) across ALL 4 cards in Home's `2×2` grid (`DISTANCE DRIVEN`, `FUEL CARD LIMIT`, `SERVICE DUE`, and tile #4 `MONTH SPEND`).
   - Add full-width `_RecentFuelLogCard` directly above `_LatestServiceCard` using identical card height (`minHeight: 82`), `14px` padding, `12px` radius, `1px` hairline border, `[⛽] RECENT FUEL LOG • #runId | See all >` header, and right-aligned mono cost.
4. **Insights `FUEL GRADE COMPARISON` Bars Follow User-Customizable Fuel Preset Colors ([`calculations_view.dart`](lib/views/calculations/calculations_view.dart), [`upload_view.dart`](lib/views/upload/upload_view.dart)):**
   - Replace hardcoded `i == 0 ? c.mileageGreen : c.accentPrimary` in `_FuelGradeComparisonBarCard` with `AppTheme.hexToColor(CacheService.getFuelColorHex(name))` + leading tappable colored fuel dot beside each grade name.
   - Extract `_showManageFuelTypesDialog` / `_pickFuelColor` from `UploadView` into a shared `FuelTypeManagerDialog` helper (`lib/widgets/fuel_type_manager_dialog.dart`) with expanded swatches + custom hex picker, callable from **both** `UploadView` (fuel gear chip) and **`Insights`** (`FUEL GRADE COMPARISON` customize button & row dots), persisting live via `GarageProvider.updateFuelTypeColor(...)` to local cache & Supabase `public.fuel_types`.
5. **Uniform Row Spacing on Settings Card ([`settings_view.dart`](lib/views/settings/settings_view.dart)):**
   - Constrain ALL 4 hairline-divided rows inside the bottom Settings card (`Notifications & Reminders`, `Account`, `User Guide`, `Developer Support`) to identical `58dp` minimum height & centered vertical alignment (compact scaled `Switch` inside `SizedBox(height: 30)` on Row 1).
6. **QA Gate (`v3.4.2+31`):** Bump `version.dart` + `pubspec.yaml` to `3.4.2+31`, add widget tests asserting per-vehicle Home graph/pill binding + Signal Red `+ Log` retention, equal Home 2×2 card & matching `Recent Fuel Log`/`Latest Service` card heights, equal Settings row heights, and `CalculationsView` custom fuel preset bar binding; pass `dart analyze lib test` + `flutter test` and verify Dark Cockpit & Swiss Light builds on device.

---

#### 8.10 Pure OLED Obsidian Borderless (`A2 Darker`), Account Profiles, Input HUD & v3.4.3 Polish (Milestone 10.3 • `v3.4.3+32`) `[DONE on feat/v3-dev • 2026-12-04]`
*(Approved from real-device DEV QA on `v3.4.2+31`. Interactive palette selection: `A2 Borderless OLED Lift` darkened cleanly to `#0E0E12` card surface inside [`tadren_dark_palettes_explorer.html`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/tadren_dark_palettes_explorer.html) and [`tadren_v3_4_3_review_plan.md`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/tadren_v3_4_3_review_plan.md).)*

1. **Locked Visual Token Overhaul — `A2 Darker` Borderless OLED Obsidian ([`lib/theme/app_theme.dart`](lib/theme/app_theme.dart)):**
   - Eliminate the washed-out grey boxed look (`#151517` + `#262629` outlines around every tile) in Dark mode:
     - `canvasBg`: **`#000000`** (True OLED void)
     - `surfaceCard`: **`#0E0E12`** (Darker `A2` borderless slate-black — refined darker than `#101014` while preserving clean separation on pitch black without chalky outlines)
     - `surfaceElevated`: **`#17171D`** (Nested controls, pills, avatar badge, focus fields)
     - `navBarBg`: **`#050507`**
     - `cardBorder` *(new `AppSemanticColors` field, passed into `ThemeData.cardTheme` & shared across all card containers)*: **`Colors.transparent`** (`0px` outer card borders in Dark mode) vs **`#DCDCD8`** (`1px` subtle hairline retained in **Swiss Light** `#F4F4F0`/`#FFFFFF` mode so white cards remain crisp).
     - `subtleBorder`: **`#1B1B22`** in Dark — reserved strictly for **internal hairlines & form dividers** (`Divider`, `DividerThemeData`, `_SpecHairlineGrid` cell seams, grouped Settings/Utilities row separators, `_FuelTimelineCard` internal divider, `OutlineInputBorder`, sparkline baseline), **never** wrapping outer cards in Dark Obsidian.
     - `textPrimary`: **`#FFFFFF`** · `textSecondary`: **`#B6B6BE`** · `textMuted`: **`#84848D`**
     - `accentPrimary`: **`#E63946`** (Dark) / **`#D62839`** (Light)
   - **Kill Green Material / Chip Bleed:** Update `_buildTheme` `ColorScheme.secondary: colors.accentPrimary`, `onSecondary: Colors.white`, and explicit `ChipThemeData` using `colors.accentPrimary` so all Material `ChoiceChip`s and secondary selections render in Signal Red / neutral hardware instead of green.
   - **Strict Color Discipline Across App:** Green/Yellow noise is removed from numeric telemetry (`Home`, `Insights`, `Marks`, `Utilities`, `Sub-Pages`, `Reports`). Custom colors appear **only** on: (a) active vehicle pill + Home sparkline graph, (b) fuel grade dots/bars & fuel timeline nodes, and (c) service timeline nodes & genuinely triggered expiry warnings (`<= 15/30d`, overdue, or critical card balance).

2. **Home Screen & Bottom Bar (`Marks`) ([`lib/views/home/home_view.dart`](lib/views/home/home_view.dart), [`lib/views/shell/main_shell.dart`](lib/views/shell/main_shell.dart)):**
   - **Remove Selected Vehicle Dropdown:** Remove `caretDown` (`home_view.dart:624-631`) and `VehicleAppBarTitle.showVehiclePickerSheet(...)` tap on the already-selected pill (`573-582`); horizontal side-scroll + 1-tap switching selects any vehicle cleanly while keeping `+ Garage` at end of strip. Selected pill uses `vColor` outline & dot on `#17171D` while unselected pills stay borderless `#0E0E12`.
   - **Graph-to-Card Breathing Space (`home_view.dart:364`):** Increase vertical spacing below `_HeroTelemetrySection` sparkline to the `2×2` `MetricTile` grid from `16dp` $\rightarrow$ **`26dp`**.
   - **Top-Right Profile Avatar (`home_view.dart:307-320`):** Replace Settings `gear` `IconButton` with a reusable **`30–32px` circular `UserAvatarWidget`** (renders custom uploaded avatar image, Google `user_metadata` photo, or crisp initial letter badge `'A'` / Guest silhouette) navigating to **`SettingsView`** (`Account & Settings`).
   - **Neutralize Home `Fuel Card Limit` Tile (`390-410`) & Monochrome Cards:** Render healthy Fuel Card balance text in `c.textPrimary` (White) and progress fill in `c.accentPrimary` (Signal Red), reserving amber/red strictly for low/critical alerts. Enforce equal borderless `#0E0E12` styling across the `2×2` grid, `_RecentFuelLogCard`, and `_LatestServiceCard`.
   - **Bottom Navigation Bar (`main_shell.dart:250-435`):** Rename tab index `2` **`Logs` $\rightarrow$ `Marks`** (in both bottom bar & wide `NavigationRail`, retaining `listBullets` icon) and increase bottom bar height slightly (`padding: vertical 8` / `~68–72dp` content height above bottom system inset).

3. **Account & Settings, Editable User Profile (`DB + Storage`) & `About Tadren` ([`lib/views/settings/settings_view.dart`](lib/views/settings/settings_view.dart), [`lib/services/supabase_service.dart`](lib/services/supabase_service.dart), [`lib/providers/auth_provider.dart`](lib/providers/auth_provider.dart)):**
   - **Header (`settings_view.dart:604-618`):** Rename `'Settings & Garage'` $\rightarrow$ **`'Account & Settings'`** and remove the top-right `'TADREN ${AppVersion.appVersion}'` version badge.
   - **Top `Account` Card (above `THEME MODE`):** Borderless `#0E0E12` card (`EdgeInsets.all(14)`) with left **`52px` circular `UserAvatarWidget`**, top **Display Name** (`custom_name ?? googleFullName ?? emailName ?? 'Guest Rider'`), bottom **Email ID** (`auth.userEmail`), and trailing chevron.
   - **Edit Profile Popup / Modal Sheet (`_showProfileEditDialog` / `_showAccountSheet`):**
     - **Editable Fields:** Display Name input + Change Photo action (using existing `file_picker` dependency in `pubspec.yaml`, client-side square center-crop & downscale to **`256×256` JPEG `~25–35 KB`** max) with **`Save`**, **`Reset to Default`**, and **`Sign Out`** (plus Set Password / Sign-In prompt for Email/Guest users).
     - **Backend Storage Footprint (`011_v3_user_profiles_avatars.sql`):**
       - New table `public.user_profiles` (`user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE`, `custom_name TEXT`, `custom_avatar_url TEXT`, `updated_at TIMESTAMPTZ DEFAULT now()`) with strict `auth.uid() = user_id` RLS + GRANTs (`~100 bytes/row` — zero base64 blobs stored in Postgres; Google OAuth metadata stays intact in `auth.users` for zero-cost reset).
       - Supabase Storage bucket `'avatars'` saving **at most one overwritten file per user (`avatars/{userId}.jpg`, `upsert: true`)** with cache-busted timestamp query parameter (`~25–35 KB/user`, deleted cleanly on `Reset to Default`). Local `CacheService` caches resolved profile name & URL offline.
   - **Bottom Consolidated Card (`957-1055`):**
     - Remove standalone `Account`, `User Guide`, and `Developer Support` rows from the main Settings screen.
     - Keep strictly **2 uniform rows** (`58dp` minHeight, internal `1px #1B1B22` divider): **`Notifications & Reminders`** (switch + tap) and **`About Tadren`** (`>`).
     - **`About Tadren` Popup / Sheet:** Centered **Sample 19A Logo** (`assets/logo.png`, `68px`), **`AppVersion.display`** (`Tadren - 3.4.3 (32)`), slogan **`Every run leaves a mark.`**, concise About Tadren description, followed cleanly by two uniform action rows: **`User Guide >`** and **`Developer Support >`**.

4. **Log Fill-Up Sheet & Floating System-Keyboard HUD ([`lib/views/upload/upload_view.dart`](lib/views/upload/upload_view.dart), [`lib/widgets/service_editor.dart`](lib/widgets/service_editor.dart)):**
   - **Header & Selector Sizing (`upload_view.dart:394-418`):** Remove top-right `×` close button (`drag handle` / Android system back / scrim tap dismiss cleanly); widen & heighten **`[Fuel | Service]`** `ModeToggleBar` (`width: 156–168`, `height: 36–38`).
   - **Full-Width Row 2 (`503-595`):** Replace fixed horizontal scroll chips with a balanced full-width `Row` so `[Full Tank | Partial]`, `[Fuel Card]`, and `[Date]` fill right-edge space cleanly with zero trailing dead void.
   - **Proportionate Card Heights & Scrollable `Optional` (`801-960`):** Increase **`RATE / TRIP / EST`** live telemetry bar (`minHeight: 46–48`, neutral `c.textSecondary`/`c.textPrimary` for `EST` instead of green) and **`Optional: Station, Density, Remark`** header row (`minHeight: 46–48`) so cards balance vertically across the sheet. Ensure expanding `Optional` scrolls smoothly (`Scrollable.ensureVisible` + `bottom: viewInsets.bottom + 72`) when the system keyboard opens.
   - **System Keyboard Live-Input HUD (Both Fuel & Service Modes):** Whenever the system keyboard is visible (`MediaQuery.viewInsetsOf(context).bottom > 0`) on Fuel (`_useCustomKeypad == false` or `Optional` fields) OR Service (`ServiceFormBody`), pin a compact floating **`KeyboardInputHud`** bar directly above the keyboard showing **`ACTIVE FIELD LABEL`** (`COST (₹)`, `LITRES (L)`, `ODOMETER (km)`, `FUEL STATION`, `SERVICE NAME`, `NOTES`, etc.), **real-time typed value** in crisp mono/bold text, and **`Prev` / `Next` / `Done`** controls so typing into lower fields covered by the keyboard is never blind.

5. **Insights (`lib/views/calculations/calculations_view.dart`, [`lib/widgets/mileage_trend_card.dart`](lib/widgets/mileage_trend_card.dart)):**
   - Increase `Fuel | Service` `ModeToggleBar` height (`34` $\rightarrow$ **`38–40`**).
   - Remove the **`[Colors]`** button header chip (`calculations_view.dart:163-197`) next to `FUEL GRADE COMPARISON` *(bars & dots continue reading user preset `CacheService.getFuelColorHex(...)`; per-grade dots in `BREAKDOWN BY FUEL GRADE` & `UploadView` dialog stay customizable)*.
   - Change green/yellow telemetry figures (`OVERALL TELEMETRY` lines `110-149`, `BREAKDOWN BY FUEL GRADE` lines `336-363`) to **clean White (`c.textPrimary`)**; change top-right `Latest Mileage` indicator in **`Mileage Performance Trend`** (`mileage_trend_card.dart:133-140`) from `c.mileageGreen` to **Grey (`c.textSecondary`)**.

6. **Marks (`Logs`) Page ([`lib/views/logs/logs_view.dart`](lib/views/logs/logs_view.dart), [`lib/widgets/service_editor.dart`](lib/widgets/service_editor.dart)):**
   - **Fix `Service -> Fuel -> All` Filter Bug (`logs_view.dart:89-118`):** Decouple internal tab switching (`_setFilter`) from external notification (`_onExternalModeChange` / `serviceModeNotifier`) so tapping **`Service`** and then tapping **`Fuel`** transitions cleanly to **`Fuel`** and does **not** snap back to **`All`**.
   - **Header & Segmented Bar (`logs_view.dart:763-843`):** Change title to `'Marks'`, remove top-right **`PDF`** AppBar button, and raise **`[All | Fuel | Service]`** height (`34` $\rightarrow$ **`38–40`**).
   - **Dynamic Timeline Dots (`_TimelineEvent.nodeColor` `1020-1026`) & Grey Mileage (`_FuelTimelineCard` `1113-1115`):**
     - In both **`All`** and **`Fuel`** views: render each Fuel dot using **`AppTheme.hexToColor(CacheService.getFuelColorHex(fuelLog!.fuelType))`** and each Service dot using **`c.costAmber` (yellow)**.
     - Render mileage figures (`18.82 km/L`, `'Partial'`, `'In Tank'`) in **clean Grey (`c.textSecondary`)** across both `All` and `Fuel`.
   - **Always Show `Fuel Type` Next to Litres Filled (`_FuelTimelineCard` `1116-1218`):**
     - **Row 1 Left:** Show `#${log.runId}` + **Station Name** (`log.stationName`) when present (plus compact date `• 28 Nov`); when station name is blank/null, fill that reserved slot cleanly with **`Formatters.compactDate(log.date)`**.
     - **Row 2 (`+175 km  |  ● Standard Petrol • 7.9 L  |  ₹857`):** Always show **`log.fuelType`** (with small fuel color dot) directly before **`Formatters.liters(log.litersToFill)`** regardless of whether a fuel station name was provided.

7. **Utilities, Sub-Pages (`9–12`) & Reports ([`utilities_view.dart`](lib/views/utilities/utilities_view.dart), [`fuel_cards_view.dart`](lib/views/utilities/fuel_cards_view.dart), [`pollution_certificate_view.dart`](lib/views/utilities/pollution_certificate_view.dart), [`insurance_view.dart`](lib/views/utilities/insurance_view.dart), [`vehicle_fc_view.dart`](lib/views/utilities/vehicle_fc_view.dart), [`reports_view.dart`](lib/views/utilities/reports_view.dart)):**
   - Strip `c.mileageGreen` fills across `UtilitiesView` (`_MatteFuelCardGauge` & `_GloveboxRow` badges for Fuel Cards, PUC, Insurance, Vehicle FC): use **pure White numbers (`c.textPrimary`) + grey labels (`c.textSecondary`) + Signal Red (`c.accentPrimary`) progress bars & healthy/primary accents** *(keeping `c.costAmber` strictly when expiring-soon warnings trigger)*.
   - Propagate **`A2 Darker` (`#0E0E12`) borderless OLED Obsidian cards + White telemetry + Signal Red accents** uniformly across all 4 Utilities sub-pages (`FuelCardsView`, `PollutionCertificateView`, `InsuranceView`, `VehicleFcView`).
   - **Reports (`reports_view.dart:353-478`):** Eliminate green `ChoiceChip` highlights (`ThemeData` fix) and switch **`CSV Sheet (.csv)`** `_FormatChipCard` (`accent: c.accentPrimary` at line `471`) + buttons cleanly to **Signal Red**.

8. **SQL (`011`) & QA Gate (`v3.4.3+32`):** Create & verify DEV migration [`supabase_migrations/011_v3_user_profiles_avatars.sql`](supabase_migrations/011_v3_user_profiles_avatars.sql) (`public.user_profiles`, `avatars` bucket, `app_config` `3.4.3+32`), bump `version.dart` + `pubspec.yaml` to `3.4.3+32`, update tests (Dark borderless `cardBorder`, `Marks` `Service -> Fuel` filter transition, Home avatar/spacing/no-caret pill, `_FuelTimelineCard` always showing fuel type beside liters, `ReportsView` & `CalculationsView` zero green noise, `UploadView` keyboard HUD visibility), run `dart analyze lib test` + `flutter test`, and verify DEV APK in Dark Obsidian & Swiss Light.

---

#### 8.11 Creative Signal-Red Tachometer Pull-to-Refresh (`R1` • Milestone 10.4 • `v3.4.4+33`) `[DONE on feat/v3-dev • DEV SQL Verified • Pending Device QA]`
*(Approved sample pictures: [`tadren_refresh_samples_overview.png`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/tadren_refresh_samples_overview.png) & [`tadren_refresh_motion_frames.png`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/tadren_refresh_motion_frames.png). User selection: **`R1` Tachometer Redline Sweep** locked strictly to **Signal Red (`#E63946` Dark / `#D62839` Light)** across the entire app.)*

1. **Shared Widget Architecture (`lib/widgets/tadren_refresh_indicator.dart`):**
   - Pure-Flutter drop-in replacement for stock Material `RefreshIndicator` exposing `{required Widget child, required Future<void> Function() onRefresh}` — **zero new third-party dependencies** in [`pubspec.yaml`](pubspec.yaml).
   - **Scroll Mechanics (Android + Multi-Physics Safe):** Wraps `child` in `NotificationListener<ScrollNotification>` handling **both** negative `OverscrollNotification.overscroll` (Android `ClampingScrollPhysics`) and negative `ScrollUpdateNotification.metrics.pixels` (`BouncingScrollPhysics`), mapping pull travel (`0.0 .. 84dp`) into reveal tray height (`0 -> 72dp`) cleanly with `HapticFeedback.mediumImpact()` once when crossing threshold `1.0`, guarded against concurrent duplicate refreshes, and collapsing smoothly (`220ms` `Curves.easeOutCubic`) when `onRefresh()` settles.
2. **Visual & Motion Design (`_TachometerRefreshPainter`):**
   - **Dial Geometry (`250°` motorsport arc `145° -> 395°` clockwise):** Track ring (`#1E1E26` Dark / `#DCDCD8` Swiss Light, `3.6dp` stroke, `StrokeCap.round`), 9 radial micro-ticks with upper redline ticks sharpening in Signal Red above `70%` pull, Signal Red progress sweep arc (`c.accentPrimary`), crisp needle (`Colors.white` Dark / `c.textPrimary` Light), and `4dp` Signal Red center cap.
   - **States & `JetBrains Mono` Micro-Readout (`9.5sp`):**
     - **Pulling (`0%..99%`):** Arc & needle sweep proportionally clockwise; label reads **`PULL RPM`** (`c.textMuted`).
     - **Threshold Ready (`100%`):** Redline ticks full-bright + haptic snap; label reads **`RELEASE`** (`c.accentPrimary`).
     - **Refreshing (`SYNCING`):** Label reads **`SYNCING`** (`c.textPrimary`) while needle & active redline arc sweep/oscillate gently at redline until async refresh finishes (respecting `MediaQuery.disableAnimationsOf(context)`).
   - **Accent Lock:** Remains strictly **`c.accentPrimary`** (`#E63946` Dark / `#D62839` Light) regardless of selected vehicle color.
3. **All 8 Screen Drop-In Targets:** Replace `RefreshIndicator` inside [`home_view.dart`](lib/views/home/home_view.dart), [`calculations_view.dart`](lib/views/calculations/calculations_view.dart), [`logs_view.dart`](lib/views/logs/logs_view.dart), [`utilities_view.dart`](lib/views/utilities/utilities_view.dart), [`fuel_cards_view.dart`](lib/views/utilities/fuel_cards_view.dart), [`insurance_view.dart`](lib/views/utilities/insurance_view.dart), [`pollution_certificate_view.dart`](lib/views/utilities/pollution_certificate_view.dart), and [`vehicle_fc_view.dart`](lib/views/utilities/vehicle_fc_view.dart).
4. **QA & Version Gate (`v3.4.4+33`):** Bump [`version.dart`](lib/config/version.dart) + [`pubspec.yaml`](pubspec.yaml) to `3.4.4+33` (+ DEV `app_config` bump), add widget tests validating `TadrenRefreshIndicator` overscroll trigger -> `SYNCING` -> collapse lifecycle + `R1` painter presence on refreshed screens in Dark & Light modes, verify `dart analyze lib test` + `flutter test`, and run foreground DEV APK build (`--flavor dev`).

---

#### 8.12 Post-Test Bug-Fix Batch (Milestone 10.5 • Target `v3.4.5+34`) `[DONE on feat/v3-dev • DEV SQL 013 Verified • OpenCode Re-Test Ready]`
*(Accumulating real-device test bugs & polish items one-by-one here before handing the full batch to DEV.)*

1. **BUG-02 — Deleted Fuel & Service Types Stay Retired From Active Pickers While Preserving `Marks` & `Insights` History:**
   - **Rule:** When a user deletes a Fuel Type or Service Type, it must stay removed from active selection lists (`+ Log` chips/dropdown, `Manage Fuel Types`, `Manage Service Types`) even after pull-to-refresh or app restart, while all existing historical entries keep their original type name & dot color in **`Marks` (`Logs`)** and **`Insights`**.
   - **Fix Targets:**
     1. **Stop Refresh Resurrection ([`garage_provider.dart`](lib/providers/garage_provider.dart#L998-L1140)):** In `syncFuelTypesWithCloudAndLogs` and `syncServiceTypesWithCloudAndLogs`, seed missing types from historical `logs` **only** when `cloudTypes.isEmpty` (first-time / legacy migration); once `cloudTypes` is non-empty, trust the cloud list and stop re-inserting retired types. Add an offline pending-delete queue in [`cache_service.dart`](lib/services/cache_service.dart) so offline deletes sync cleanly without resurrecting before cloud delete runs.
     2. **Preserve Historical Fuel Type on Edit ([`logs_view.dart`](lib/views/logs/logs_view.dart#L215-L312)):** Update `_showEditDialog` to include `[...garage.fuelTypes, if missing: log.fuelType]` in its `DropdownButtonFormField` (matching [`service_editor.dart`](lib/widgets/service_editor.dart#L467-L474)), so editing cost/odometer/station on an older fill-up never overwrites its retired fuel grade.
     3. **Guard Insights Color Updates ([`supabase_service.dart`](lib/services/supabase_service.dart#L657-L685)):** In `updateCloudFuelTypeColor`, only `update` existing rows in `public.fuel_types`; if the grade was retired/deleted from `fuel_types`, save the custom color hex locally via `CacheService.setFuelColorHex` without `insert`-ing it back as an active picker entry.
     4. **Clear Delete Prompt ([`fuel_type_manager_dialog.dart`](lib/widgets/fuel_type_manager_dialog.dart), [`service_editor.dart`](lib/widgets/service_editor.dart)):** When deleting a type that has existing log history, show a brief confirmation note clarifying that past entries in `Marks` & `Insights` are kept safely.
   - **Verification Check:** Delete a used fuel type (`XP95`) and a used custom service type $\rightarrow$ confirm both remain visible in `Marks` & `Insights`, can still be edited without losing their type, and do **not** reappear in `+ Log` or Manage dialogs after pull-to-refresh or reload (unit/widget test coverage in DEV QA).

2. **UI-01 — Floating Capsule Bottom Navigation Bar (`F2` Refined • [`main_shell.dart`](lib/views/shell/main_shell.dart)):**
   - *(Approved sample reference: [`media_1796490417353_0e98884d.jpg`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/.user_uploaded/media_1796490417353_0e98884d.jpg) & refined board [`tadren_floating_nav_sample.png`](../../../.gemini/antigravity/brain/2a38ddad-6bda-483c-8101-61aa3489783a/tadren_floating_nav_sample.png).)*
   - **Floating Pill Container (`mobile` `< 720dp`, keeping `NavigationRail` on tablet/wide):**
     - Set `Scaffold(extendBody: true)` in [`MainShell`](lib/views/shell/main_shell.dart#L273) so scrollable content passes smoothly beneath the detached bottom capsule.
     - Margin: `EdgeInsets.fromLTRB(16, 0, 16, 12)` inside `SafeArea(top: false)`, height `64–66dp`, full pill shape (`StadiumBorder` / `BorderRadius.circular(34)`).
     - Surface: `#18191E` (`0.94` opacity + subtle `1px #262830` hairline & soft shadow in Dark Obsidian; `#FFFFFF` `0.95` + `1px #DCDCD8` hairline & subtle shadow in Swiss Light).
   - **Keep Current Icon Style, Labels & Red Active State (No Oval Highlight Box):**
     - **Selected Tab (`Home`, `Insights`, `Marks`, `Utilities`):** Keep exact `_NavItem` layout (Phosphor bold icon + crisp label), **zero oval background highlight** — selected tab simply turns **Signal Red (`c.accentPrimary`)** while inactive tabs remain `c.textMuted` (`PhosphorIconsRegular`).
     - **Center `+ Log` CTA:** Keep the existing Signal Red (`c.accentPrimary`) **`+ Log`** stadium pill inside the floating bar (`_logPressed` press scale).
   - **Bottom Scroll Clearance:** Increase bottom `padding` on the 4 main shell views (`home_view.dart`, `calculations_view.dart`, `logs_view.dart`, `utilities_view.dart` from `24` $\rightarrow$ **`96–104dp`**) so the lowest card always scrolls completely above the floating capsule.
   - **Verification Check:** Verify floating pill margin, Signal Red active icon/label (without oval background box), `+ Log` pill, and full scroll clearance of the bottom card on `360×800` in Dark Obsidian & Swiss Light.

3. **BUG-03 — Fix Two-Column Date Field Clipping (`P0-09` • [`insurance_view.dart`](lib/views/utilities/insurance_view.dart#L293-L341), [`service_editor.dart`](lib/widgets/service_editor.dart)):**
   - **Root Cause (Emulator Verified):** On `360dp` screens, side-by-side `Expanded` date `TextFormField`s inside a `Row` lose ~`72dp` to `prefixIcon` + `contentPadding`, clipping the final character (`"2026-12-07"` $\rightarrow$ `"2026-12-0"`).
   - **Fix Targets:** Use compact `prefixIconConstraints: BoxConstraints(minWidth: 32)` + `contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 13)` (or drop `prefixIcon` / stack vertically when `< 380dp` or text scale `> 1.15×`) in both `InsuranceView` (`Valid From *` / `Valid To *`) and `ServiceFormBody` (`Service Date` / `Next Due Date`) so full `YYYY-MM-DD` dates display cleanly with zero clipping.

4. **UI-02 — Fix PUC AppBar & Input Label Truncation (`P1-11` • [`pollution_certificate_view.dart`](lib/views/utilities/pollution_certificate_view.dart#L179-L267)):**
   - Change `VehicleAppBarTitle(title: 'Pollution Certificate')` (line `179`) to **`'PUC Certificate'`** (or `'PUC'`) so the title never clips to `"Pollution Certi…"` next to the vehicle switcher pill.
   - Change `'PUC Expiry Date (YYYY-MM-DD)'` (line `267`) to **`'PUC Expiry Date'`** so the label stays 100% readable at both `1.0×` and `1.3×`.

5. **UI-03 — Swiss Light & Input Border Contrast Polish (`P0-08` • [`app_theme.dart`](lib/theme/app_theme.dart#L46-L78)):**
   - Fix measured WCAG `< 4.5:1` Light-mode pairs from emulator audit: update `AppSemanticColors.light` `costAmber` `#B26A00` $\rightarrow$ **`#8A5200` (`5.79:1`)**, `textMuted` `#747478` $\rightarrow$ **`#6B6B70` (`4.81:1`)**, and add dedicated `inputBorder` (`#85857F` Light / `#6A6A76` Dark applied strictly inside `InputDecorationTheme`, leaving Dark `#0E0E12` cards borderless).
   - *(All other baseline audit items in `UI test result.md` that conflict with borderless `#0E0E12` cards, custom vehicle color pills, `'km/L'`, or zero-scroll `+ Log` keypad remain intentionally excluded.)*

6. **FEAT-01 — Driving Licence Multi-Entry Page (`utilities_view.dart`, `lib/views/utilities/driving_licence_view.dart`, `013_v3_driving_licences.sql`):**
   - **Scope (User / Fleet-Level — NOT Vehicle-Dependent):** Owned strictly by `user_id` (not tied to `vehicle_id`), so switching vehicles in Garage never hides licences and fleet owners can track multiple drivers' licences in one place (`AppBar` shows plain `'Driving Licence'`, no `VehicleAppBarTitle`).
   - **Utilities Entry ([`utilities_view.dart`](lib/views/utilities/utilities_view.dart)):** Insert a **`Driving Licence`** `_GloveboxRow` inside the Glovebox card right below `Vehicle FC` (above `Reports & Data Backup`) with `PhosphorIconsRegular.identificationCard`, subtitle `'Personal & driver licences'`, and live trailing status badge (`ADD` muted when empty, `'2 LICENCES'` white/grey, or `'Xd SOON'` amber / `'EXP'` red on imminent/expired validity).
   - **Driving Licence Page (`DrivingLicenceView`) & Fields:**
     - Mirrors `InsuranceView` multi-card CRUD using locked `A2 Darker` (`#0E0E12`) borderless OLED cards + Swiss Light compatibility + `TadrenRefreshIndicator`.
     - Add / Edit Modal Bottom Sheet collects 4 fields: **`Licence No. *`** (required), **`Remark`** (optional — e.g. driver name or licence class), **`Valid From *`** (date picker), and **`Valid To *`** (date picker enforcing `valid_to >= valid_from`, using `BUG-03` non-clipping side-by-side or compact date layout).
   - **Model, Offline Cache, Notifications & SQL (`013`):**
     - Add `DrivingLicence` model (`lib/models/driving_licence.dart` with `<= 30 days` expiring-soon evaluation), `SupabaseService` + `CacheService` (user-scoped offline storage + Guest support) + `GarageProvider.drivingLicences` CRUD, and expiry reminder alerts in `NotificationService`.
     - Create idempotent DEV migration [`supabase_migrations/013_v3_driving_licences.sql`](supabase_migrations/013_v3_driving_licences.sql): `public.driving_licences` (`id`, `user_id`, `licence_no`, `remark`, `valid_from`, `valid_to`, `created_at`, `updated_at`, `valid_to >= valid_from` check), `idx_driving_licences_user_valid_to`, strict `auth.uid() = user_id` RLS + `authenticated` GRANTs, and `app_config` update (`3.4.5+34`).

7. **TELEM-01 — Firebase Crashlytics & Feature-Usage Analytics (`pubspec.yaml`, `lib/services/telemetry_service.dart`, `android/app/build.gradle.kts`):**
   - **Packages (`pubspec.yaml`):** Add `firebase_core`, `firebase_crashlytics`, and `firebase_analytics` (`flutter pub add` resolved cleanly for Flutter SDK).
   - **Dual-Flavor Isolation (Owner Firebase Console Setup Required Before Build):**
     - Apply Google Services + Crashlytics Gradle plugins in [`android/app/build.gradle.kts`](android/app/build.gradle.kts) / `android/settings.gradle.kts`.
     - Separate DEV vs PROD Firebase projects/apps: place `android/app/src/dev/google-services.json` (`com.fuellogger.app.dev`) and `android/app/src/prod/google-services.json` (`com.fuellogger.app`) *(never mix DEV test crashes with PROD users; if a flavor's `google-services.json` is not yet added locally, guard `Firebase.initializeApp()` gracefully in `TelemetryService` so unit/widget tests & local runs never fail)*.
   - **Crash & Error Capture (`main_dev.dart` / `main_prod.dart` / `main.dart` + `TelemetryService`):**
     - Wire `FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError` and `PlatformDispatcher.instance.onError` (gated via `Crashlytics.setCrashlyticsCollectionEnabled(true)` cleanly; tag `app_flavor`, `app_version`, and safe custom keys like `vehicle_count` — **no** PII/emails/notes/licence numbers).
   - **Candidate "Tadren Pro" Feature Analytics (Privacy-Safe Events Only):**
     - Track non-PII counts/booleans via `TelemetryService.logEvent(...)` so usage data informs future paid gating:
       - `fuel_logged` (`is_partial`, `has_fuel_card`)
       - `service_logged` (`service_type`)
       - `vehicle_added` (`total_vehicles` — measures `> 2` vehicle demand)
       - `report_exported` (`format: pdf | csv`, `scope`)
       - `csv_imported` (`rows_count`)
       - `fuel_card_added`, `puc_updated`, `insurance_added`, `fc_updated`, `driving_licence_added` (`total_licences` — measures fleet/driver demand)
   - **Compliance & QA (`v3.4.5+34`):** Update [`PRIVACY_POLICY.md`](PRIVACY_POLICY.md) (`Crash logs & anonymized feature usage`) and note Play Console **Data Safety** update required before PROD cutover; add unit tests mocking/no-oping `TelemetryService` cleanly in `flutter test`.

8. **Mandatory Post-Dev Execution, DEV SQL Run (`013`) & OpenCode Re-Test Handoff (`v3.4.5+34`):**
   - **Step A (Run DEV SQL Right After Dev Completes):** As soon as `supabase_migrations/013_v3_driving_licences.sql` and all Milestone 10.5 Dart changes are implemented, the DEV chat MUST run & verify `013_v3_driving_licences.sql` directly on **DEV Supabase (`qjwuajdcyrdlnjplvtsr.supabase.co` via `supabase_mcp` `apply_migration`/`execute_sql`)** — confirming `public.driving_licences` table, RLS policies, GRANTs, `app_config` `3.4.5+34`, and verifying `011` (`user_profiles` + `avatars` bucket) is active on DEV. *(NEVER touch PROD `hjprefmnofrqyjocihto.supabase.co`.)*
   - **Step B (Analyze, Test & Build DEV APK):** Bump [`version.dart`](lib/config/version.dart) + [`pubspec.yaml`](pubspec.yaml) to `3.4.5+34`, add unit/widget tests covering `BUG-02`, `UI-01`, `BUG-03`, `UI-02`, `UI-03`, `FEAT-01`, and `TELEM-01`, verify `dart analyze lib test` + `flutter test`, and run synchronous foreground `flutter build apk --flavor dev -t lib/main_dev.dart --release`.
   - **Step C (Push & Signal OpenCode Re-Test):** Update `instructions.md`, check off Milestone 10.5 in `Plannings.md`, commit & push `feat/v3-dev`, and clearly report SQL + build confirmation so OpenCode can immediately run its emulator re-test.

---

#### 8.13 Commercial Utilities & Trips Accounting (Milestone 11 • Target `v3.5.0+35`) `[DONE on feat/v3-dev • DEV SQL 014 Verified • 93/93 Tests Passed]`
*(Design & storage decisions approved `2026-12-09`. Apply SQL migration `014` strictly to **DEV Supabase `qjwuajdcyrdlnjplvtsr` ONLY** — never PROD `hjprefmnofrqyjocihto` while Play Store reviews `v2.17.3+24`.)*

1. **FEAT-02 — Road Tax (Commercial) & Permits (Commercial) in Utilities ([`utilities_view.dart`](lib/views/utilities/utilities_view.dart), [`vehicle.dart`](lib/models/vehicle.dart), `lib/models/vehicle_permit.dart`, `lib/views/utilities/road_tax_view.dart`, `lib/views/utilities/permits_view.dart`):**
   - **Vehicle-Scoped With Explicit Bracket Label:** Unlike user-level Driving Licences, both Road Tax and Permits depend strictly on the active `vehicle_id` (`VehicleAppBarTitle` enabled on both pages so users can switch commercial vehicles inline), and both carry explicit **`(Commercial)`** bracket context in titles/rows:
     - **`UtilitiesView` Glovebox Rows:** Add **`Road Tax (Commercial)`** (subtitle `'Commercial tax validity & alerts'`) and **`Permits (Commercial)`** (subtitle `'Route & short-term permits'`) cleanly below `Vehicle FC`, ensuring titles ellipsize cleanly alongside trailing status badges at `360dp` width & `1.3×` text scale.
   - **Road Tax (Commercial) — Single Entry Per Vehicle:**
     - Persisted directly on `public.vehicles` (`road_tax_valid_from DATE`, `road_tax_valid_to DATE` with `road_tax_valid_to >= road_tax_valid_from` constraint).
     - `RoadTaxStatus { notSet, valid, expiringSoon, expired }` in `Vehicle` (`roadTaxExpiringSoonDays = 30`).
     - **`RoadTaxView`** mirrors [`VehicleFcView`](lib/views/utilities/vehicle_fc_view.dart) layout using [`CompactDateField`](lib/widgets/compact_date_field.dart) (`Valid From`, `Valid To`), status banner card, **Save**, and **Clear** controls — no renewal-month presets needed.
   - **Permits (Commercial) — Multiple Entries Per Vehicle With Dynamic Short-Permit Alerting:**
     - Persisted in new `public.vehicle_permits` (`id`, `user_id`, `vehicle_id`, `permit_for TEXT NOT NULL`, `valid_from DATE NOT NULL`, `valid_to DATE NOT NULL`, `valid_to >= valid_from`).
     - **`PermitsView`** mirrors [`InsuranceView`](lib/views/utilities/insurance_view.dart) with bottom-sheet editor collecting **`Permit For`** (required string input with quick-tap helper chips like `National Permit`, `State Permit`, `Temporary Trip Permit`), **`Valid From`**, and **`Valid To`**.
     - **Dynamic Expiry Warning Window:** Compute inclusive validity span (`validityDays = validTo - validFrom + 1`):
       - **Short permit (`validityDays < 15`):** notify **`5 days`** before expiry (`alertThresholdDays = 5`), preventing instant false alarms on 7–14 day commercial permits.
       - **Standard / Long permit (`validityDays >= 15`):** notify **`15 days`** before expiry (`alertThresholdDays = 15`).
   - **Expiry Notifications ([`notification_service.dart`](lib/services/notification_service.dart)):** Wire **Road Tax** IDs (`_idRoadTaxAlert = 2011`, `_idRoadTaxReminder = 2012`, `30d` window) and **Permits** IDs (`_idPermitAlert = 2013`, `_idPermitReminder = 2014`, per-permit dynamic `5d` / `15d` threshold), plus immediate re-evaluation helpers on save.

2. **FEAT-03 — Trips Cost Builder & Tracker Across `+ Log`, `Marks`, and `Insights` (`lib/models/trip.dart`, `lib/models/trip_item.dart`, `lib/views/upload/trips_upload_body.dart`, [`upload_view.dart`](lib/views/upload/upload_view.dart), [`logs_view.dart`](lib/views/logs/logs_view.dart), [`calculations_view.dart`](lib/views/calculations/calculations_view.dart), [`main_shell.dart`](lib/views/shell/main_shell.dart)):**
   - **Segmented Mode Navigation:** Reuse [`CockpitSegmentedBar<T>`](lib/widgets/mode_toggle_bar.dart) to upgrade `+ Log` (`UploadView`) & `Insights` (`CalculationsView`) from `Fuel | Service` $\rightarrow$ **`Fuel | Service | Trips`**, and `Marks` (`LogsView`) from `All | Fuel | Service` $\rightarrow$ **`All | Fuel | Service | Trips`** (adapting compact modal sheet header width on `360dp` screens cleanly; update `MainShell` cross-tab helpers for direct `Trips` jumps).
   - **Interactive List Workflow Inside `+ Log -> Trips` (`TripsUploadBody`):**
     1. **Start Trip:** Enter **`Trip Name`** (required), **`Start Location (Point A)`** (required), **`Start Odometer`** (`km`, pre-filled from latest known vehicle odometer), and optional **`Round Trip`** toggle $\rightarrow$ tapping **`Start Trip`** creates an **`open`** trip persisted immediately via `CacheService` + Supabase so progress survives navigation or mid-trip fill-up logging.
     2. **Open Trip Sequential List & `+ Add` Controls:** Shows Start Location A pinned first, followed sequentially by user-added items via 4 crisp add actions:
        - **`+ Location`:** Add destination stop(s) (`Location B`, `C`, …) + 1-tap **`Return to <Start Location>`** round-trip shortcut chip.
        - **`+ Fuel`:** Picker listing active vehicle's `fuel_logs`. Enforce strict **1-trip exclusivity** (already-linked logs show `"Linked to <Trip Name>"` and cannot be double-linked to a second trip).
        - **`+ Service`:** Picker listing active vehicle's `service_logs` with strict **1-trip exclusivity**.
        - **`+ Expense`:** Category presets (**`Parking`**, **`Food`**, **`Stay`**, **`Toll`**, **`Other`**) + required custom **`Expense Name`** + **`Price`**.
     3. **End & Close Trip (`End Odometer` & Used-Fuel Cost Avoiding Tank Remainder):**
        - Tapping **`End & Close Trip`** opens a completion sheet collecting **`End Odometer`** (`>= Start Odometer`), calculating **`Trip Distance = End Odo − Start Odo`**.
        - **Used Fuel Cost Calculation (`TripCostCalculator`):**
          - **Priority 1 — Linked Fuel Run Mileage (Exact):** When linked `FuelLog`(s) have a closed full-fill cycle (`calculatedMileage > 0` / `costPerKm > 0` via [`TelemetryEngine`](lib/services/telemetry_engine.dart)), calculate from **that specific fuel run's `costPerKm`** using odometer overlap `[max(run.fromOdo, tripStartOdo), min(run.toOdo, tripEndOdo)]` (or closed-run weighted `costPerKm × tripDistanceKm`). This ensures an unused tank remainder or outside-trip driving is **excluded** from trip cost.
          - **Priority 2 — Open Tank / No Run Closed Yet (Estimated):** While a linked fill is still the latest open fill (`calculatedMileage == 0`), temporarily estimate via `tripDistanceKm × (run.costPerLtr / vehicleAvgMileage)` (or `vehicleSummary.avgCostPerKm` when no fuel logs are linked), flagged clearly as estimated until the next Full fill closes the run (auto-recalculated when closing fill arrives). Always provide an optional **`Override Used Fuel Cost`** input on close/edit.
          - Linked fuel fill-up amounts (`fuelCost` paid at pump) appear cleanly in the trip item list as reference only; **`Total Trip Cost = Effective Used Fuel Cost + Linked Service Cost + Other Expenses`**.
   - **`Marks -> Trips` & `Insights -> Trips`:**
     - `Marks`: Trip cards appear in `All` (sorted chronologically by `startedAt`) and `Trips` tabs displaying `OPEN` / `CLOSED` badge, route (`A → B → A`), `km` distance, breakdown chips (`Used Fuel`, `Service`, `Expenses`), and `Total Trip Cost`. Tapping a card opens a **Trip Detail & Edit Sheet** (inspect items, reopen a closed trip to append missed expenses, adjust `End Odometer` / fuel override, or delete trip).
     - `Insights -> Trips`: KPI tiles (**Total Trips**, **Total Trip Distance**, **Total Trip Spend**, **Avg Cost / Trip**, **Avg Trip Cost / km**), **`fl_chart`** expense-mix breakdown (`Used Fuel`, `Service`, `Stay`, `Food`, `Parking / Toll / Other`), and top-cost trips list.

3. **Deferred Scope Note — Fuel Pump & Odometer Pictures (`Option A Confirmed`):**
   - Explicitly **excluded from `v3.5.0+35`** to protect Supabase Free Tier quotas (`500 MB` Postgres DB / `1 GB` Storage, since 2 photos per recurring fill-up would scale linearly toward `~10,000` compressed fill-ups max across all users vs constant-size user avatars in [`011_v3_user_profiles_avatars.sql`](supabase_migrations/011_v3_user_profiles_avatars.sql)). No image capture dependencies (`image_picker`) or storage bucket changes added in M11.

4. **Offline Cache, Supabase Sync, Analytics & DEV Execution Gate (`v3.5.0+35`):**
   - **Cache & Provider ([`cache_service.dart`](lib/services/cache_service.dart), [`supabase_service.dart`](lib/services/supabase_service.dart), [`garage_provider.dart`](lib/providers/garage_provider.dart)):** Full guest/offline JSON caching + Supabase CRUD for `road_tax_valid_*`, `vehicle_permits`, `trips`, and `trip_items`, plus `GarageProvider` lookup sets preventing duplicate Fuel/Service log linking across trips.
   - **Analytics ([`telemetry_service.dart`](lib/services/telemetry_service.dart)):** Privacy-safe non-PII events: `road_tax_updated`, `permit_added` (`is_short_permit`), `trip_started` (`is_round_trip`), `trip_closed` (`items_count`, `has_service`, `has_expenses`).
   - **SQL Migration (`supabase_migrations/014_v3_commercial_docs_trips.sql` — DEV ONLY First):**
     - Load `supabase-postgres-best-practices` skill first.
     - Add `vehicles.road_tax_valid_from`, `vehicles.road_tax_valid_to` (+ date-order CHECK), `public.vehicle_permits`, `public.trips`, `public.trip_items` with `(SELECT auth.uid()) = user_id` + parent ownership `EXISTS` checks in RLS `WITH CHECK`, FK indexes (`user_id`, `vehicle_id`, `trip_id`), **global partial unique indexes** `idx_trip_items_unique_fuel_log` & `idx_trip_items_unique_service_log` (`WHERE ... IS NOT NULL`), `touch_updated_at()` triggers, and DEV `app_config` update (`3.5.0+35`).
     - Run & verify `014` on **DEV Supabase (`qjwuajdcyrdlnjplvtsr`) ONLY** right after DEV finishes (never touch PROD `hjprefmnofrqyjocihto`).
   - **QA, Version Bump & Push (`v3.5.0+35`):**
     - Bump [`version.dart`](lib/config/version.dart) + [`pubspec.yaml`](pubspec.yaml) to `3.5.0+35`.
     - Add `test/milestone11_test.dart` covering `Vehicle.roadTaxStatus`, `VehiclePermit` (`< 15d -> 5d` vs `>= 15d -> 15d`), `TripCostCalculator` (odometer run-mileage overlap + open-tank fallback + 1-trip uniqueness), and `360dp / 1.3×` widget overflow checks for `RoadTaxView`, `PermitsView`, `TripsUploadBody`, `LogsView`, and `CalculationsView`.
     - Run `dart analyze lib test` + `flutter test` + synchronous foreground `flutter build apk --flavor dev -t lib/main_dev.dart --release`, update `instructions.md`, check off M11 here, and push `feat/v3-dev`.

---

#### 8.14 Production Cutover, UX Review Batch, Guest Removal, PROD Key Isolation & Store Media (Milestone 12 • Target `v3.5.1+36`) `[DONE on feat/v3-dev & main • PROD SQL 001–015 Verified • 106/106 Tests Passed • Signed AAB Built]`
*(Play Store Gate Passed: `Fuel Logger v2.17.3+24` is live on Google Play Production (`2026-12-11`). Includes [`instructions.md` (L484–514)](instructions.md#L484-L514): Milestone 12 PROD cutover + emulator UX improvements (`DEV` first, then `PROD`). Verified baseline on `2026-12-14`: `PROD` Supabase `hjprefmnofrqyjocihto` currently holds only the 4 `v2.17.3` tables (`app_config`, `fuel_logs`, `fuel_types`, `vehicles`), and `store_assets/screenshots/user_inputs/` holds 6 source `1440×2938` screenshots.)*

1. **UX-12.1 — Utilities Days-Left Format & Lowest Insurance Days (`# days Left`) ([`utilities_view.dart`](lib/views/utilities/utilities_view.dart), [`insurance_view.dart`](lib/views/utilities/insurance_view.dart)):**
   - **Days Left Label:** Replace `'${d}d OK'` across Utilities Glovebox badges (`Pollution Certificate`, `Insurance Policies`, `Vehicle FC`, `Road Tax (Commercial)`, `Permits (Commercial)`) with **`'$d ${d == 1 ? 'day' : 'days'} Left'`** (e.g., `120 days Left`, `1 day Left`; keep `'TODAY'` on `0d` and `'EXP'` when expired). Update existing test expectation `'d OK'` in [`milestone10_3_obsidian_test.dart`](test/milestone10_3_obsidian_test.dart#L525) and verify `360dp / 1.3×` fit with zero overflow.
   - **Lowest Insurance Days on Insurance Card & Row:**
     - Fix `UtilitiesView._insuranceBadge` priority bug (currently checks `activePolicies` before `expiringSoon`): evaluate all policies with `remainingDays >= 0` and always show the **lowest remaining days** (`days Left` in `c.costAmber` when `<= 15d` soon; `EXP` only when expired with no active renewal ahead).
     - Add `_InsuranceStatusBanner` summary card at the top of `InsuranceView` (mirroring `_PermitsStatusBanner`) showing the policy with the **lowest days left**, and sort policy cards by soonest expiry (`validTo` ascending).

2. **UX-12.2 — Fuel Cards Over-Limit Toggle & Negative Balance Display ([`fuel_card.dart`](lib/models/fuel_card.dart), [`fuel_cards_view.dart`](lib/views/utilities/fuel_cards_view.dart), [`utilities_view.dart`](lib/views/utilities/utilities_view.dart), [`upload_view.dart`](lib/views/upload/upload_view.dart), [`formatters.dart`](lib/utils/formatters.dart)):**
   - **Per-Card `allowOverlimit` Flag (`bool`, default `false`):** Add `allow_overlimit BOOLEAN NOT NULL DEFAULT false` to `public.fuel_cards` in new migration `supabase_migrations/015_v3_fuel_cards_overlimit.sql` (`004` already allows `limit_used > card_limit`).
   - **Negative Currency Helper (`Formatters.signedCurrency`):** Add `signedCurrency` in [`formatters.dart`](lib/utils/formatters.dart) (since `Formatters.currency` returns `'₹--'` for `<= 0`) to format negative card balance cleanly as **`-₹450`** / **`-₹450.50`**.
   - **Over-Limit Behavior & Toggle:**
     - Add **`Allow Over-Limit`** switch in `_FuelCardEditorSheet` (and quick toggle / `'OVER LIMIT'` status badge on `_FuelCardItem` in `FuelCardsView`).
     - When **`allowOverlimit == true`**: `FuelCard.remaining` computes un-clamped `cardLimit - limitUsed` (negative when `limitUsed > cardLimit`), displayed in `c.accentPrimary` Signal Red (`-₹450`) across `FuelCardsView`, `UtilitiesView._MatteFuelCardGauge`, and `UploadView` card selector; editor permits `Already Used > Monthly Limit` and `+ Log` permits fill-ups exceeding the monthly limit.
     - When **`allowOverlimit == false`**: `FuelCard.remaining` clamps at `>= 0.0` (preserving `milestone1_test.dart:26`), and `+ Log` alerts cleanly instead of exceeding the limit unless the user enables Over-Limit.

3. **UX-12.3 — Reports Extended for Fuel, Service & Trips ([`reports_view.dart`](lib/views/utilities/reports_view.dart), [`report_service.dart`](lib/services/report_service.dart), [`csv_service.dart`](lib/services/csv_service.dart)):**
   - **Multi-Category Selection (`Fuel`, `Service`, `Trips`):** Upgrade `ReportsView` section `2. DATA INCLUDED` from 3 radio-like `ChoiceChip`s (`Fuel | Service | Both`) to multi-select `FilterChip`s for **`Fuel`**, **`Service`**, and **`Trips`** (allowing any 1, 2, or all 3; enforce at least 1 selected).
   - **Export Engine:** Add `ReportService.filterTrips`, `CsvService.exportTripsToCsv`, and Trip metrics + Trips table sections in `ReportService.generatePdf(...)` and `generateCsv(...)`. Update matched count summary (`X fuel + Y service + Z trips matched`) while keeping optional `trips` defaults backward-compatible for `milestone8_test.dart` / `milestone9_10_test.dart`.

4. **UX-12.4 — Settings User Guide Update ([`user_guide_sheet.dart`](lib/views/settings/user_guide_sheet.dart)):**
   - Update [`UserGuideSheet`](lib/views/settings/user_guide_sheet.dart) in OLED card sections covering all current v3.5 capabilities: Fuel Cycles (`F` vs `P`), **Service Logs & Due Reminders**, **Trips Cost Accounting** (`Start/End Odo` run-rate calculation excluding unused tank fuel, 1-trip log lock, expenses), **Utilities Glovebox** (Road Tax 30d & Dynamic `<15d -> 5d` Permits, Insurance lowest-days banner, FC, PUC, Driving Licences), **Fuel Cards** (resets & Over-Limit toggle), **Reports (PDF/CSV for Fuel, Service & Trips)**, and Cloud Sync / Themes / Tachometer PTR.

5. **PROD-01 — Remove Guest Login Strictly in Production (`!AppConfig.isDev`) ([`login_view.dart`](lib/views/auth/login_view.dart), [`auth_provider.dart`](lib/providers/auth_provider.dart)):**
   - Keep `'Continue as Guest (Offline)'` active in **DEV** (`AppConfig.isDev == true`) and **hide/disable Guest Login completely in PROD** (`AppConfig.isDev == false`):
     - [`login_view.dart`](lib/views/auth/login_view.dart#L880-L910): Wrap `'Continue as Guest (Offline)'` button in `if (AppConfig.isDev) ...[...]`.
     - [`auth_provider.dart`](lib/providers/auth_provider.dart#L176-L180): Guard `continueAsGuest()` with `if (!AppConfig.isDev) return;` and remove Guest-mode fallback instructions at lines `423` & `432` when `!AppConfig.isDev`.

6. **PROD-02 — Keep Only PROD Keys in PROD App ([`env_prod.dart`](lib/config/env_prod.dart), [`prod/google-services.json`](android/app/src/prod/google-services.json), [`main.dart`](lib/main.dart)):**
   - Verified isolated PROD configuration: `main.dart -> main_prod.dart` (`EnvProd.init()`), PROD Supabase `hjprefmnofrqyjocihto`, PROD Google Web Client ID `376743404421-kuj7117qutn4svh9lff4o3i97tom44br.apps.googleusercontent.com`, Firebase `tadren-prod` (`com.fuellogger.app`), and release keystore [`android/key.properties`](android/key.properties) — zero DEV credentials in PROD builds.

7. **MEDIA-01 — Regenerate Play Store Screenshots & Login-Themed Feature Graphic ([`store_assets/make_screenshots.py`](store_assets/make_screenshots.py)):**
   - Read 6 `1440×2938` images from `store_assets/screenshots/user_inputs/` (`Home.jpg`, `Log.jpg`, `Insights.jpg`, `Marks.jpg`, `Utilities.jpg`, `Login.jpg`).
   - Edit `Login.jpg` to cleanly remove `'Continue as Guest (Offline)'` and re-center `'Create account'`.
   - Generate framed `1080×1920` screenshots `01_home.png`–`06_login.png` and regenerate Login-themed `store_assets/feature_graphic_1024x500.png` (`#000000` Matte Carbon, `TADREN` watermark, diagonal dark/Signal Red `#E63946` telemetry lines, Tadren logo, `BIKE • CAR • FLEET`, `"Every run leaves a mark."`).

8. **PROD-03, DEV QA First & Signed PROD Bundle (`v3.5.1+36`):**
   - [x] **Step A (DEV First — SQL `015` + Tests + DEV APK):** Create `supabase_migrations/015_v3_fuel_cards_overlimit.sql` (`fuel_cards.allow_overlimit` + DEV `app_config` `3.5.1+36`), run `015` on **DEV Supabase (`qjwuajdcyrdlnjplvtsr`) ONLY**, add `test/milestone12_test.dart` (covering `UX-12.1`..`12.4`, `PROD-01/02`, and `360dp / 1.3×` checks), run `dart analyze lib test` + `flutter test` + build/verify DEV APK (`flutter build apk --flavor dev -t lib/main_dev.dart --release`).
   - [x] **Step B (Fresh PROD Backup + Full PROD Migrations `001`–`015`):** Export backup snapshot of **PROD Supabase (`hjprefmnofrqyjocihto`)** to `FuelLogger-Backups\pre_v3_5_1_prod\`, then apply `001` through `015` sequentially onto PROD (verify `min_supported_build = 24` initially on PROD `app_config` so existing `v2.17.3+24` users aren't force-locked out mid-rollout; verify `avatars` bucket, RLS, and tables).
   - [x] **Step C (Bump Version, Build Signed `.aab`, Archive & Merge):** Bump [`version.dart`](lib/config/version.dart) + [`pubspec.yaml`](pubspec.yaml) to **`3.5.1+36`**, run synchronous foreground `flutter build appbundle --flavor prod -t lib/main_prod.dart --release`, archive `.aab` + `mapping.txt` + `symbols/` to `FuelLogger-Backups\v3.5.1-build36\`, update `instructions.md`, check off Milestone 12 here, merge `feat/v3-dev` $\rightarrow$ `main` (tag `v3.5.1-build36`), push to `origin`, and output Play Store listing text, `store_assets/` paths, and `.aab` path for upload.

---

#### 8.15 UX Simplification, Theme Modes, Trips Split & Notification Fixes (Milestone 13 • `v3.5.2+37` — DEV ONLY) `[DONE — DEV v3.5.2+37]`
*(Scope & UX decisions confirmed `2026-12-15` from [`instructions.md` (L493–502)](instructions.md#L493-L502) & [`UI test result.md`](UI%20test%20result.md). **TARGET STRICTLY DEV (`feat/v3-dev`, DEV Supabase `qjwuajdcyrdlnjplvtsr`, DEV APK `--flavor dev`) ONLY** — do **NOT** touch `main`, PROD Supabase `hjprefmnofrqyjocihto`, or build `.aab` until DEV passes full QA and user explicitly approves PROD rollout.)*

1. **FIX-13.1 — Stop Notification Repeats When Switching Vehicles ([`notification_service.dart`](lib/services/notification_service.dart), [`garage_provider.dart`](lib/providers/garage_provider.dart)):**
   - **Root Cause:** `GarageProvider.switchVehicle()` invokes `_loadLogsForActiveVehicle()` $\rightarrow$ `NotificationService.evaluateTelemetryNotifications()` (`allowImmediateOsAlerts` always enabled), and overlapping calls (`loadGarage()` vs rapid `switchVehicle()`) lack an async lock so stale `triggered` key sets let `_showNow` chime repeatedly while switching vehicles.
   - **Fix Targets:**
     - Add an async mutex / coalescer in `NotificationService.evaluateTelemetryNotifications(...)` plus a synchronous in-memory `_sessionShownKeys` set alongside persistent `CacheService.addTriggeredAlertKey` (add key to `triggered` & `_sessionShownKeys` synchronously BEFORE `await _showNow`).
     - Add `bool allowImmediateOsAlerts = true` parameter to `evaluateTelemetryNotifications(...)`: pass **`allowImmediateOsAlerts: false`** from `GarageProvider.switchVehicle(...)` so manual vehicle switching quietly updates `zonedSchedule` future reminders & unread Bell Inbox (at most once per key) without triggering repeated immediate OS tray banners/sounds.

2. **FEAT-13.1 — Restore `'Standard / Unleaded'` & Rename Added Fuel Types ([`garage_provider.dart`](lib/providers/garage_provider.dart), [`fuel_type_manager_dialog.dart`](lib/widgets/fuel_type_manager_dialog.dart), [`supabase_service.dart`](lib/services/supabase_service.dart), [`cache_service.dart`](lib/services/cache_service.dart), [`csv_service.dart`](lib/services/csv_service.dart), [`fuel_log.dart`](lib/models/fuel_log.dart)):**
   - **Canonical Default Fuel Name:** Flip `'Standard petrol'` back to **`'Standard / Unleaded'`** (title case) across `FuelLog.fromJson`, `CacheService.getCachedFuelTypes` (migrating `'Standard petrol'` $\rightarrow$ `'Standard / Unleaded'`), `GarageProvider.syncFuelTypesWithCloudAndLogs`, `CsvService`, and SQL migration `016` (`handle_new_user()` trigger + existing rows).
   - **Rename Any Added Fuel Type:**
     - Add an **Edit / Rename** icon button (`PhosphorIconsRegular.pencilSimple`) to every fuel grade row inside [`ManageFuelTypesDialog`](lib/widgets/fuel_type_manager_dialog.dart) opening a compact rename prompt (non-empty + duplicate case-insensitive guard).
     - Add `GarageProvider.renameFuelType(String oldName, String newName)` + `SupabaseService.renameCloudFuelType(oldName, newName)`: atomically updates `fuel_types`, updates **all historical `fuel_logs`** (`eq('user_id', uid).ilike('fuel_type', oldName)` + local cached logs across all user vehicles so `Marks` & `Insights` never fragment), and preserves custom fuel color hex (`CacheService`).

3. **UX-13.1 — Simplified Theme Names (`Light`, `Dark`, `System`) + `Black Mode` ([`theme_provider.dart`](lib/providers/theme_provider.dart), [`app_theme.dart`](lib/theme/app_theme.dart), [`app.dart`](lib/app.dart), [`settings_view.dart`](lib/views/settings/settings_view.dart), [`cache_service.dart`](lib/services/cache_service.dart)):**
   - **Theme Mode Labels:** Rename [`SettingsView`](lib/views/settings/settings_view.dart#L750-L785) tiles from `'Cockpit' | 'Swiss Light' | 'System'` to clean **`'Light' | 'Dark' | 'System'`**.
   - **Dark vs. Black Mode (Option 4A Confirmed):**
     - **`Dark` (`AppTheme.darkTheme`):** Soft Dark Slate palette (`canvasBg: #121318`, `surfaceCard: #1B1C24`, `surfaceElevated: #232530`, `subtleBorder: #2A2D39`) for comfortable low-glare reading indoors and outdoors.
     - **`Black Mode` (`AppTheme.blackTheme`):** Persistent `bool isBlackMode` in `ThemeProvider` / `CacheService`, surfaced via a **`Black Mode`** switch directly beneath the Theme selector (active whenever `Dark` or dark-resolved `System` is in use), switching dark surfaces to **Pure `#000000` OLED Black** (`canvasBg: #000000`, `surfaceCard: #0E0E12`, `surfaceElevated: #17171D`, borderless cards).

4. **FEAT-13.2 — Trip Cost Split Options (`Whole Trip` vs. `Selected Items`) ([`trip.dart`](lib/models/trip.dart), [`trip_item.dart`](lib/models/trip_item.dart), [`trip_cost_calculator.dart`](lib/services/trip_cost_calculator.dart), [`trips_upload_body.dart`](lib/views/upload/trips_upload_body.dart), [`trip_detail_sheet.dart`](lib/views/logs/trip_detail_sheet.dart)):**
   - **Equal Split Only (`÷ N` people — no unequal custom per-person amounts):**
     - Persist split configuration on `Trip` (`splitMode: 'none' | 'whole' | 'selected'`, `splitCount >= 2`, `splitIncludeFuel`, `splitIncludeService`) + per-item `isSplit` boolean on `TripItem`.
     - Inside **`TripsUploadBody`** & **`TripDetailSheet`**, add a clean **`Split Trip Cost`** control/sheet letting user pick:
       1. **`People Count (N)`** (`2`, `3`, `4`, or custom `2–99`).
       2. **`What to Split`:** **Whole Trip Cost** (`totalTripCost ÷ N`) OR **Select Items** (checkboxes on `Used Fuel`, `Service`, and each `Expense` item so user splits only chosen items while keeping personal expenses unsplit).
     - Display live **`Split Total`**, **`Per Person Share`**, and **`Your Unsplit Cost`**, plus a **Copy Split Summary** button and compact split pill on `TripTimelineCard` when enabled.

5. **FIX-13.2 — Round-Trip End Point in Trip Items, Trip Date Picker & Edit Round-Trip Switch Visibility ([`trips_upload_body.dart`](lib/views/upload/trips_upload_body.dart), [`trip_detail_sheet.dart`](lib/views/logs/trip_detail_sheet.dart), [`garage_provider.dart`](lib/providers/garage_provider.dart)):**
   - **Round-Trip Auto End Location (`END • <Point A>`):** When `isRoundTrip == true` and destination stop(s) exist, closing the trip (or saving updated header/stops) automatically ensures a closing `<Start Location>` location item (`END • RETURN TO <Point A>`) appears at the end of `trip_items` if the last location stop differs from `startLocation`, AND renders an explicit **`END • POINT A`** return stop inside `TripTimelineSection` & `TRIP ITEMS` list.
   - **Trip Date Picker (Start & Edit):** Add a **`Trip Date`** picker ([`CompactDateField`](lib/widgets/compact_date_field.dart) / calendar picker defaulting to Today) inside **Start New Trip** (`TripsUploadBody`) and **Edit Trip Info** (`_EditTripDetailsModalSheet`), persisting chosen `startedAt` date so back-dated trips sort accurately in `Marks` & filter accurately in `Reports`.
   - **Edit Trip Round-Trip Switch Visibility:** In [`_EditTripDetailsModalSheet`](lib/views/upload/trips_upload_body.dart#L3113-L3143) (and Start Trip), replace low-contrast dark `Switch.adaptive` styling with explicit high-contrast inactive/active thumb & track colors (`inactiveThumbColor`, `inactiveTrackColor`, `trackOutlineColor`), `minHeight: 48dp` full-row tap target, and bottom sheet scroll clearance so the control stays unmistakably visible in Dark, Black, and Light modes at `360dp / 1.3×`.

6. **UX-13.2 — `UI test result.md` Bonus Fix & Simple UI Upgrades (`UI-S1`..`S5` Confirmed):**
   - **Home Fuel Card Over-Limit Parity ([`home_view.dart` L163](lib/views/home/home_view.dart#L163)):** Replace `primaryCard.remaining <= 0 ? '₹0' : ...` with `Formatters.signedCurrency` + Signal Red / `'OVER LIMIT'` styling when `allowOverlimit == true` so Home matches `UtilitiesView` & `FuelCardsView` (`UI test result.md` L51 catch).
   - **UI-S1 (Plain Copy, Zero `1.3×` Ellipsis):** Replace dense uppercase jargon (`GLOVEBOX BAY`, `DISTANCE DRIVEN`, `FUEL CARD LIMIT`, `EXPIRING SOON`) with crisp everyday labels (`Documents`, `Distance`, `Card Balance`, `# days Left`) so `1.3×` Home/Utilities cards read cleanly without `'DISTANCE DRI…'` clipping (`UI test result.md` L84).
   - **UI-S2 (2-Group Utilities):** Split the 8-row Utilities card into **Card 1: Vehicle & Fuel** (`Fuel Cards`, `Insurance`, `PUC`, `Vehicle FC`, `Driving Licence`) and **Card 2: Commercial & Reports** (`Road Tax (Commercial)`, `Permits (Commercial)`, `Reports & CSV Backup`).
   - **UI-S3 (44–48dp Tap Targets & Calm Spacing):** Increase `CockpitSegmentedBar`, chip controls, and compact icon buttons from `34–38dp` to **`44–48dp`** hit height (`UI test result.md` L83 baseline fix) with `14–16dp` spacing.
   - **UI-S4 & UI-S5 (Calm Cards & Simplified Trips Chrome):** Limit `Marks` Trip/Fuel/Service cards to at most 2 primary focal points + 1 quiet subtitle line (`date • distance • items`); streamline `+ Log -> Trips` active header to a compact expandable Total bar + clean 1-strip `+ Add` action dock (`Stop`, `Fuel`, `Service`, `Expense`, `Split`).

7. **DEV SQL Migration `016`, Tests & DEV APK Gate (`v3.5.2+37` — DEV ONLY):**
   - **Create & Execute `supabase_migrations/016_v3_m13_trips_split_fuel_rename.sql` on DEV Supabase (`qjwuajdcyrdlnjplvtsr`) ONLY:**
     - Load `supabase-postgres-best-practices` first.
     - Rename `'Standard petrol'` $\rightarrow$ `'Standard / Unleaded'` in `public.fuel_types` & `public.fuel_logs` + update `handle_new_user()` trigger.
     - Add `split_mode`, `split_count`, `split_include_fuel`, `split_include_service` on `public.trips` and `is_split` on `public.trip_items` (plus updated `app_config` `3.5.2+37` on DEV).
     - **NEVER run `016` on PROD (`hjprefmnofrqyjocihto`), edit `main`, or build a PROD `.aab` until DEV QA is approved by User.**
   - **Bump Version & Verify:** Update [`version.dart`](lib/config/version.dart) + [`pubspec.yaml`](pubspec.yaml) to **`3.5.2+37`**; add `test/milestone13_test.dart` covering notification dedupe across vehicle switches, `'Standard / Unleaded'` + fuel type rename cascade, `ThemeProvider` (`Light/Dark/System` + `Black Mode`), `Trip` split calculations + auto round-trip end stop + trip date picker, `HomeView` negative card balance, and `360×800` at `1.3×` overflow/tap-target checks.
   - Run `dart analyze lib test` + `flutter test` + synchronous foreground `flutter build apk --flavor dev -t lib/main_dev.dart --release`, update `instructions.md`, check off M13 here, and push `feat/v3-dev`. *(Wait for explicit user confirmation before moving to PROD!)*

---

#### 8.16 Fuel Switch Contrast, Black Mode Copy, Trip Split Dock Cleanup & `1.3×` UI Polish (Milestone 13.1 • `v3.5.3+38` — DEV ONLY) `[DONE — DEV v3.5.3+38]`
*(Scope & UX decisions confirmed `2026-12-16` from [`instructions.md` (L501–506)](instructions.md#L501-L506) & [`UI test result.md`](UI%20test%20result.md). **TARGET STRICTLY DEV (`feat/v3-dev`, DEV Supabase `qjwuajdcyrdlnjplvtsr`, DEV APK `--flavor dev`) ONLY** — hold `main`, PROD Supabase `hjprefmnofrqyjocihto`, and signed `.aab` until DEV QA passes and user explicitly approves PROD promotion.)*

1. **FIX-13.1.1 — Fuel Card `Allow Over-Limit` Switch Visibility When Turned ON ([`fuel_cards_view.dart`](lib/views/utilities/fuel_cards_view.dart)):**
   - **Root Cause:** `_FuelCardItem` passes deprecated `activeColor: c.accentPrimary` to `Switch(...)`; under Flutter 3.50 Material 3, `activeColor` sets `activeThumbColor` (`c.accentPrimary`) while `AppTheme.switchTheme.trackColor` ALSO renders `c.accentPrimary`, making thumb and track identical Signal Red when ON.
   - **Fix Targets:** Remove `activeColor: c.accentPrimary`, pass **`activeThumbColor: Colors.white`** and **`activeTrackColor: c.accentPrimary`** explicitly, and switch `materialTapTargetSize: MaterialTapTargetSize.padded` for clean `48dp` accessibility across Light, Dark, and Black modes.

2. **UX-13.1.1 — Remove `Black Mode` Subtitle Under Black Mode Option ([`settings_view.dart`](lib/views/settings/settings_view.dart)):**
   - Inside `_BlackModeRow`, remove `'Pure #000000 OLED black surfaces'` (`SizedBox(height: 2)` + subtitle `Text`) so the row renders cleanly as `'Black Mode'` + trailing `Switch` (`minHeight: 50`), keeping the disabled Light-mode `Tooltip`.

3. **FIX-13.1.2 — Hide Empty `Service` / `Used Fuel` Checkboxes in Trip Split `Select Items` ([`trips_upload_body.dart`](lib/views/upload/trips_upload_body.dart), [`trip_cost_calculator.dart`](lib/services/trip_cost_calculator.dart)):**
   - **Root Cause:** `_TripSplitModalSheet` renders `_SplitCheckboxRow(title: 'Service')` and `'Used Fuel'` unconditionally under `Select Items` even when the trip has no service items (`preview.serviceCost <= 0`) or fuel cost, and `_includeService` initializes from `Trip.splitIncludeService = true`.
   - **Fix Targets:**
     - Compute `hasFuelRow = currentTrip.fuelItems.isNotEmpty || preview.effectiveUsedFuelCost > 0` and `hasServiceRow = currentTrip.serviceItems.isNotEmpty || preview.serviceCost > 0`.
     - Conditionally render `'Used Fuel'` (`Key('split_include_fuel_checkbox')`) only when `hasFuelRow`, and `'Service'` (`Key('split_include_service_checkbox')`) only when `hasServiceRow` (render clean empty hint if fuel, service, and itemized expenses are all absent).
     - Default `_includeService` to `false` when `t.serviceItems.isEmpty`, persist `false` for hidden fuel/service toggles inside `_saveSplit`, and explicitly guard `effectiveUsedFuelCost > 0` / `serviceCost > 0` in `TripCostCalculator.calculate` (`splitModeSelected`).

4. **UX-13.1.2 — Remove `Split` from Trip `APPEND ITEM` / `ADD TO TRIP` Dock ([`trips_upload_body.dart`](lib/views/upload/trips_upload_body.dart), [`trip_detail_sheet.dart`](lib/views/logs/trip_detail_sheet.dart)):**
   - **Target:** Remove `'Split'` (`Key('trip_add_split_btn')`) from `TripAddActionsGrid` (`Stop | Fuel | Service | Expense` only) so it no longer appears next to `Expense` under `APPEND ITEM` (`Marks → Trip`) or `ADD TO TRIP` (`+ Log → Trips`).
   - **Placement Preserved:** Keep `_TripSplitSection` inside [`TripDetailSheet`](lib/views/logs/trip_detail_sheet.dart) positioned right above `Reopen Trip` & `Edit Odo / Fuel` (and `End & Close Trip` while open) as the single Split configuration & summary entry point.

5. **UX-13.1.3 — `UI test result.md` Cosmetic & `1.3×` Ellipsis Polish ([`user_guide_sheet.dart`](lib/views/settings/user_guide_sheet.dart), [`metric_tile.dart`](lib/widgets/metric_tile.dart), [`utilities_view.dart`](lib/views/utilities/utilities_view.dart), [`reports_view.dart`](lib/views/utilities/reports_view.dart)):**
   - **User Guide Updates (`§3`, `§7` & header):** Replace legacy `'Cockpit Dark, Swiss Light & Tachometer PTR'` / `'Cockpit (borderless OLED Obsidian Dark), Swiss Light, or System'` copy with **`Light, Dark, Black Mode & Tachometer PTR`**, add `Trip Date` + `Equal Cost Split` summary under `§3`, and update the sheet subtitle to `'Fuel, service, trips, documents & reports guide'`.
   - **Eliminate `1.3×` Ellipsis (`360×800` at `1.3×` font scale):**
     - [`MetricTile`](lib/widgets/metric_tile.dart): Wrap single-line `subtitle` inside `FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft)` so Home `'OVER LIMIT • <Card>'` never truncates to `'OVER LIMIT • H…'`.
     - [`UtilitiesView`](lib/views/utilities/utilities_view.dart): Wrap `'PRIMARY FUEL CARD'` header inside `FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft)` (balancing adjacent status pill `maxWidth: 175`) so it never clips to `'PRIMARY FU…'`.
     - [`ReportsView`](lib/views/utilities/reports_view.dart): Set `minHeight: 48` on `_FormatChipCard` and wrap `'PDF Report (.pdf)'` / `'CSV Sheet (.csv)'` inside `FittedBox(fit: BoxFit.scaleDown)` (preserving existing test keys/strings in `milestone10_3_obsidian_test.dart`) so neither clips at `1.3×`.

6. **DEV Version Bump, DEV `app_config` `017`, Tests & DEV APK Gate (`v3.5.3+38` — DEV ONLY First):**
   - Bump [`version.dart`](lib/config/version.dart) + [`pubspec.yaml`](pubspec.yaml) to **`3.5.3+38`**; create & apply idempotent `supabase_migrations/017_v3_tadren_app_config_3_5_3.sql` updating DEV `public.app_config` (`3.5.3`, build `38`, `min_supported_build = 24`) on DEV Supabase (`qjwuajdcyrdlnjplvtsr`) ONLY.
   - Sync version assertions (`3.5.3 (38)`) across `milestone8_test.dart`, `milestone9_10_test.dart`, `milestone11_test.dart`, `milestone12_test.dart`, `milestone13_test.dart`, and add **`test/milestone13_1_test.dart`** verifying all 5 items (`FIX-13.1.1`, `UX-13.1.1`, `FIX-13.1.2`, `UX-13.1.2`, `UX-13.1.3`) at `360dp / 1.3×`.
   - Run `dart analyze lib test`, `flutter test`, and synchronous foreground `flutter build apk --flavor dev -t lib/main_dev.dart --release`; update `instructions.md`, check off `8.16`, and push `feat/v3-dev`. *(Do **NOT** touch `main` or PROD until DEV QA passes and user explicitly approves PROD promotion!)*

---

#### 8.17 Simple UI Redesign & Automated Google Play PROD Release (Milestone 14 • `v3.6.0+39` — Stage 1 DEV Complete, Stage 2 PROD Held) `[STAGE 1 DEV DONE — 3.6.0+39]`
*(Scope & UX decisions confirmed `2026-12-16` from [`instructions.md` (L509–512)](instructions.md#L509-L512). **EXECUTE STAGE 1 ON DEV (`feat/v3-dev`, DEV Supabase `qjwuajdcyrdlnjplvtsr`, DEV APK `--flavor dev`) FIRST.** Hold Stage 2 (`main`, PROD Supabase `hjprefmnofrqyjocihto`, automated Play `.aab` upload & review submission) until DEV QA passes and user explicitly approves PROD cutover.)*

1. **UI-14.1 — Theme Mode Divider Removal, `Vehicles & Garage` Sheet & `isCommercial` Flag ([`settings_view.dart`](lib/views/settings/settings_view.dart), [`vehicle.dart`](lib/models/vehicle.dart), [`garage_provider.dart`](lib/providers/garage_provider.dart), [`supabase_service.dart`](lib/services/supabase_service.dart)):**
   - **Theme Card Divider:** Remove `Divider(height: 1, color: c.subtleBorder)` between the `Light | Dark | System` selector and `_BlackModeRow` (`settings_view.dart`), tightening vertical padding so both controls sit cleanly inside one unified card.
   - **Settings Consolidation (`Vehicles & Garage ›`):** Replace the expanded inline `VEHICLE CUSTOMIZATION` block (`dropdown + Rename + Delete + 10 color dots + custom rainbow swatch + 5 vehicle icons`) with a compact `_SettingsActionRow(key: Key('settings_row_vehicles'))` showing active vehicle name, vehicle count, and optional `Commercial` tag. Tapping opens `_ManageVehiclesModalSheet` housing vehicle switching, `+ Add Vehicle`, `Rename`, `Delete`, icon & color customization, and a per-vehicle **`Commercial Vehicle` Switch (`Key('vehicle_commercial_switch')`)**.
   - **Model & Backend:** Add `bool isCommercial` (`default: false`, JSON `'is_commercial'`, `copyWith`) to `Vehicle`, `SupabaseService.updateVehicleCommercial(...)`, and `GarageProvider.setActiveVehicleCommercial(...)` with `CacheService` offline mirror.

2. **UI-14.2 — Personal vs. Commercial Gating in Utilities ([`utilities_view.dart`](lib/views/utilities/utilities_view.dart)):**
   - Compute `showCommercialDocs = (vehicle?.isCommercial ?? false) || (vehicle?.roadTaxValidFrom != null) || (vehicle?.roadTaxValidTo != null) || permits.isNotEmpty;` so existing commercial drivers never lose visibility.
   - When `showCommercialDocs == false` (default for personal bikes/cars), hide `Road Tax (Commercial)` and `Permits (Commercial)` completely, showing Group 2 as **`REPORTS & BACKUP`** (`Reports & CSV Backup`) with a subtle 1-line hint pointing to `Settings → Vehicles & Garage` to enable commercial docs.

3. **UI-14.3 — Simplify `+ Log → Fuel` ([`upload_view.dart`](lib/views/upload/upload_view.dart)):**
   - **Auto-Hide Single-Grade Fuel Bar:** Render the horizontal Fuel Type chips + Gear row **only when `garage.fuelTypes.length > 1`**; for single-grade users, auto-select `garage.fuelTypes.first` silently and place a compact `Fuel Grade: $_selectedFuelType • Manage Grades ›` row inside the collapsible `More Details` card.
   - **Calm Chrome:** Convert the boxed `Live Telemetry Bar` (`RATE / TRIP / EST. km/L`) into a lightweight borderless inline text row and rename `'Optional: Station, Density, Remark (#N)'` to plain **`More Details (Station, Notes, #${entryNum})'`**.

4. **UI-14.4 — Simplify `HomeView` & Unify AppBar Switcher ([`home_view.dart`](lib/views/home/home_view.dart)):**
   - **Unified AppBar Switcher:** Remove the horizontal `_VehiclePillStrip` below Home's AppBar (`home_view.dart:391–394`) and place a compact tappable `[• ActiveVehicle ▾]` pill alongside `'Tadren'` in Home's AppBar (opening `VehicleAppBarTitle.showVehiclePickerSheet`, keeping `'Tadren'` visible).
   - **Single Unified `_RecentActivityCard`:** Merge `_RecentFuelLogCard` and `_LatestServiceCard` into one calm `_RecentActivityCard(key: Key('home_recent_activity_card'))` showing the latest record across Fuel, Service, and Trips (with `'See all ›'` opening `History`), or a clean empty CTA.

5. **UI-14.5 — Simplify `Insights` ([`calculations_view.dart`](lib/views/calculations/calculations_view.dart)):**
   - **Hide Single-Grade Duplicates:** Render `FUEL GRADE COMPARISON` and `BREAKDOWN BY FUEL GRADE` strictly when **`summary.byFuelType.length > 1`**.
   - **Streamline `OVERALL TELEMETRY` to 6 Essential Cells:** Keep `TOTAL DISTANCE`, `AVG MILEAGE`, `TOTAL SPEND`, `RUNNING COST`, `TOTAL FUEL VOLUME`, and `BEST MILEAGE` (dropping redundant `LATEST MILEAGE` & `LOWEST MILEAGE`).

6. **UI-14.6 — Rename `'Marks'` → `'History'` ([`main_shell.dart`](lib/views/shell/main_shell.dart), [`logs_view.dart`](lib/views/logs/logs_view.dart), [`user_guide_sheet.dart`](lib/views/settings/user_guide_sheet.dart), [`trips_upload_body.dart`](lib/views/upload/trips_upload_body.dart)):**
   - Rename bottom nav bar & NavigationRail tab `'Marks'` → **`'History'`**, update `LogsView` AppBar `VehicleAppBarTitle(title: 'History')`, and update user-facing `'Marks'` copy in `UserGuideSheet` & `TripsUploadBody`.

7. **REL-14.1 — Approval-Gated Google Play PROD Release Automation (`.github/workflows/play_prod_release.yml`, `store_assets/release_notes/whatsnew-en-US`):**
   - Track `store_assets/release_notes/whatsnew-en-US` (`<= 500` chars).
   - Add `workflow_dispatch` workflow guarded by **`environment: production`** (GitHub Required Reviewers approval gate): decodes `ANDROID_KEYSTORE_BASE64` + ephemeral `android/key.properties`, runs `dart analyze lib test` & `flutter test`, builds obfuscated `--flavor prod -t lib/main_prod.dart --release` `.aab` + symbols, archives `.aab` + `mapping.txt` + debug symbols, and uploads `.aab` + `whatsnew-en-US` via **`r0adkll/upload-google-play@v1`** (`GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`) to `track: production` (`status: completed` or `draft`).
   - *One-time prerequisite before Stage 2 CI run:* User adds `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEYSTORE_PASSWORD` secrets + `production` Environment reviewer in GitHub.

8. **SQL `018`, Tests & Two-Stage Gate (`v3.6.0+39`):**
   - **Stage 1 (DEV ONLY First):** Bump [`version.dart`](lib/config/version.dart) + [`pubspec.yaml`](pubspec.yaml) to **`3.6.0+39`**; create & apply `supabase_migrations/018_v3_m14_vehicle_commercial_config.sql` (`vehicles.is_commercial`, backfill vehicles with existing road tax/permits, DEV `app_config` `3.6.0+39`) on DEV (`qjwuajdcyrdlnjplvtsr`) ONLY; sync impacted milestone tests (`milestone6`–`milestone13_1`) + add `test/milestone14_test.dart`; run `dart analyze lib test`, `flutter test`, and foreground `flutter build apk --flavor dev -t lib/main_dev.dart --release`; push `feat/v3-dev`.
   - **Stage 2 (PROD Cutover — ONLY After DEV QA Passes & Approval):** Export PROD backup (`FuelLogger-Backups\pre_v3_6_0_prod\`), apply **`016`** + **`018`** to PROD (`hjprefmnofrqyjocihto`), verify guest login disabled in `!AppConfig.isDev`, merge `feat/v3-dev` → `main` (`v3.6.0-build39`), and trigger `.github/workflows/play_prod_release.yml` (`track: production`, `release_status: completed`) with approval to submit `.aab` + release notes to Google Play review.

---

#### 8.18 DEV UX Polish, Modern Dropdowns, 25-Day Fill Nudge & Full Security Lock-Down (Milestone 15 • Target `v3.6.1+40` — DEV ONLY First) `[DONE — DEV v3.6.1+40]`
*(Scope & decisions confirmed `2026-12-17` from [`instructions.md` (L515–522)](instructions.md#L515-L522), [`UI test result.md`](UI%20test%20result.md), & [`Vulnerability test result.md`](Vulnerability%20test%20result.md). **TARGET STRICTLY DEV (`feat/v3-dev`, DEV Supabase `qjwuajdcyrdlnjplvtsr`, DEV APK `--flavor dev`) ONLY** — hold `main`, PROD Supabase `hjprefmnofrqyjocihto`, and Stage 2 `.aab` cutover until DEV UI + Security QA passes.)*

1. **UI-15.1 — Modern App-Wide Dropdown Component (`lib/widgets/tadren_dropdown_field.dart`):**
   - Create reusable `TadrenSelectOption<T>`, `TadrenDropdownField<T>` (`FormField<T>` wrapper, `borderRadius: 12`, `minHeight: 50`, `PhosphorIconsRegular.caretUpDown`), and `showTadrenSelectSheet<T>` (`20dp` top-rounded modal picker sheet, `48dp+` rows, optional color dot/icon, subtitle, Signal-Red active indicator + checkmark).
   - Replace all 6 classic dropdowns (`DropdownButtonFormField` / `PopupMenuButton`): [`settings_view.dart`](lib/views/settings/settings_view.dart) (`Vehicles & Garage`), [`logs_view.dart`](lib/views/logs/logs_view.dart) (`Edit Entry` Fuel Type & Fuel Card), [`fuel_cards_view.dart`](lib/views/utilities/fuel_cards_view.dart) (`Exact Reset Day 1–31`), [`service_editor.dart`](lib/widgets/service_editor.dart) (`Service Type`), and [`upload_view.dart`](lib/views/upload/upload_view.dart) (`+ Log → Fuel` Fuel Card selector).

2. **FEAT-15.1 — Change Fill-Up Reminder from 14 Days to 25 Days ([`app_notification.dart`](lib/models/app_notification.dart), [`cache_service.dart`](lib/services/cache_service.dart), [`settings_view.dart`](lib/views/settings/settings_view.dart)):**
   - Update `NotificationPreferences.fillUpNudgeDays` default and `fromJson` fallback from `14` → **`25`**.
   - Add one-time idempotent migration in `CacheService.init()` upgrading legacy untouched `14`-day saved prefs to `25`.
   - Update `SettingsView` Notifications sheet subtitle from `'in 2 weeks'` to dynamic `'Gentle check-in if no fill-up logged in ${_notifPrefs.fillUpNudgeDays} days'`.

3. **FIX-15.1 — Home `Distance` & Hero Chart Always Open `Insights → Fuel` ([`calculations_view.dart`](lib/views/calculations/calculations_view.dart), [`main_shell.dart`](lib/views/shell/main_shell.dart), [`home_view.dart`](lib/views/home/home_view.dart)):**
   - Add `ValueNotifier<int>? modeNotifier` (`0: fuel`, `1: service`, `2: trips`) to `CalculationsView` (synced via `initState`/`didUpdateWidget`/`dispose`, mirroring `LogsView.filterNotifier`).
   - Add `_insightsModeNotifier` + `_openInsightsTab(int modeIndex)` in `MainShell`, wiring Home `Distance` tile, `Hero` chart, `Fuel Spend` tile, and `'insights'` notification payload to force `_InsightsMode.fuel` even when `Insights` was previously on `Trips` or `Service`.

4. **UI-15.2 — Cohesive Pill Capsule Shapes on `+ Log → Fuel` ([`upload_view.dart`](lib/views/upload/upload_view.dart)):**
   - Unify `_FillFlagChips` (`Full Tank | Partial`), `Fuel Card` selector chip, `_CompactChipButton` (`Date`), `Fuel Grade` chips, and `Manage Fuel Types` (`gear`) into modern pill capsules (`BorderRadius.circular(22)`, height `44dp`) matching the floating bottom nav and `Mark Fill-Up` CTA.

5. **UI-15.3 — Match Trip `Start Odometer` & `Trip Date` Field Geometry ([`compact_date_field.dart`](lib/widgets/compact_date_field.dart), [`trips_upload_body.dart`](lib/views/upload/trips_upload_body.dart)):**
   - Add optional `useStandardFieldStyle` / `prefixIcon` on `CompactDateField`: in `Start New Trip` and `Edit Trip Info`, match `Start Odometer` cleanly (`isDense: false`, standard `AppTheme.inputDecorationTheme` padding `horizontal: 14, vertical: 13`, `prefixIcon: PhosphorIconsRegular.calendar`, matching `14.5–15sp` font metrics and `10dp` border radius) while keeping `ServiceEditor` / `InsuranceView` / `DrivingLicenceView` safe at `1.3×`.

6. **UI-15.4 — Replace Home `Month Spend` with `All-Time Fuel Spend` ([`home_view.dart`](lib/views/home/home_view.dart)):**
   - Replace `Month Spend` KPI tile #4 with **`Fuel Spend`** (`Formatters.currency(summary.totalFuelCost)` or `'--'`, subtitle `'${garage.fuelLogs.length} FILLS • ALL TIME'`), tapping straight into `Insights → Fuel` via `onOpenFuelInsights`.

7. **SEC-15.1 — Full Lock-Down Security Hardening (`Vulnerability test result.md` Full Scope):**
   - **`M-01` Encrypted Session & Sensitive Cache:** Add `flutter_secure_storage`; implement `SecureLocalStorage extends LocalStorage` (`lib/services/secure_storage_service.dart`) passed to `Supabase.initialize(authOptions: FlutterAuthClientOptions(localStorage: SecureLocalStorage()))` in `main_dev.dart` & `main_prod.dart` (with seamless 1-time migration from plaintext `SharedPreferences` session); encrypt `driving_licences`, `fuel_cards`, `insurances`, `permits`, `custom_user_profile` via `SecureStorageService` with `CacheService.init()` synchronous warm-up mirror & unit-test fallback.
   - **`M-02` Disable Android Auto Backup:** Set `android:allowBackup="false"`, `android:fullBackupContent="@xml/backup_rules"`, `android:dataExtractionRules="@xml/data_extraction_rules"` in [`AndroidManifest.xml`](android/app/src/main/AndroidManifest.xml) + XML exclusion rules.
   - **`M-03` Full Logout Cache Wipe:** Expand `CacheService.clearUserCache(userId: ..., vehicleIds: ...)` + `AuthProvider.signOut()` to erase all signed-out user & vehicle-scoped cached/secure keys.
   - **`M-04` CSV Formula Injection Guard:** Update `CsvService._escapeCsvCell()` ([`csv_service.dart`](lib/services/csv_service.dart)) to prefix leading `=`, `+`, `-`, `@`, `\t`, `\r` with `'` before CSV quoting.
   - **`L-01` Private `avatars` Bucket + Signed URLs:** SQL `019` sets `public = false` on `avatars` bucket and replaces `avatars_public_read` with owner-only `SELECT` (`(SELECT auth.uid())::text || '.jpg'`); `SupabaseService.uploadAvatarJpeg()` & `getUserProfile()` store `'storage://avatars/$uid.jpg'` and refresh 24h `createSignedUrl`.
   - **`L-02` Neutral Sign-Up Messaging:** Update `AuthProvider.signUpWithPassword` & `_cleanError` ([`auth_provider.dart`](lib/providers/auth_provider.dart)) to avoid confirming whether an email already exists.
   - **`L-03` Scoped `FLAG_SECURE` (`DrivingLicenceView` Only):** Add `'com.fuellogger.app/security'` MethodChannel in [`MainActivity.kt`](android/app/src/main/kotlin/com/fuellogger/app/MainActivity.kt) toggling `WindowManager.LayoutParams.FLAG_SECURE` only inside [`DrivingLicenceView`](lib/views/utilities/driving_licence_view.dart) `initState()` / `dispose()`, keeping screenshots enabled on all other screens.
   - **`L-04` Tighten Deep Links:** Add `android:host="auth"` to deep-link filters in `AndroidManifest.xml`, isolate `com.fuellogger.app.dev` into `android/app/src/dev/AndroidManifest.xml`, and restrict `resetPasswordWithPastedLink` schemes.
   - **`L-05` & `I-04` CI Pinning, Keystore Guard & PII-Safe Analytics:** Pin all actions in `.github/workflows/build_apk.yml` & `.github/workflows/play_prod_release.yml` to verified commit SHAs with `permissions: contents: read`; fail `prodRelease` Gradle builds in [`build.gradle.kts`](android/app/build.gradle.kts) if `key.properties` is missing; replace raw `service_type` in `GarageProvider.addServiceLog` analytics with `{'is_custom_type': ...}`.
   - *(Stage 2 PROD reminder `I-01`: verify legacy `vehicles`/`fuel_logs`/`fuel_types` RLS policies in Supabase Dashboard and apply `016` + `018` + `019` before PROD cutover.)*

8. **SQL `019`, Version `3.6.1+40`, Tests & DEV APK Gate:**
   - Bump [`version.dart`](lib/config/version.dart) + [`pubspec.yaml`](pubspec.yaml) to **`3.6.1+40`**; create & apply `supabase_migrations/019_v3_m15_private_avatars_config.sql` (`avatars` private bucket/RLS + DEV `app_config` `3.6.1+40`) on DEV (`qjwuajdcyrdlnjplvtsr`) ONLY.
   - Sync impacted milestone tests + add **`test/milestone15_test.dart`** covering modern dropdowns, 25-day fill nudge + migration, `Distance`/`Fuel Spend` → `Insights Fuel` redirect, pill capsule shapes, matched Trip Odo/Date heights, `Fuel Spend` Home tile, CSV injection escaping (`M-04`), full logout wipe (`M-03`), neutral signup message (`L-02`), and `360dp / 1.3×` layout pass.
   - Run `dart analyze lib test`, `flutter test`, and foreground `flutter build apk --flavor dev -t lib/main_dev.dart --release`; update `instructions.md`, check off `8.18`, and push `feat/v3-dev`. *(Hold Stage 2 PROD until DEV UI + Security re-test passes!)*


