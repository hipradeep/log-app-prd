# Firebase → Offline Migration Plan

## Goal
Migrate all style, screens, logic, components, settings, and menu options from `log_app_firebase` into `log_app_offline`, replacing Firebase/Firestore with offline storage, and copy Google Drive save/restore behavior from `study_log` into `log_app_offline`.

## Confirmed decisions
- Storage: keep hybrid **SQLite + Hive** in `log_app_offline`.
- Drive: copy **full `study_log` sync behavior** — sign-in, auto-backup, restore, account isolation, manual backup/restore, local JSON import/export.
- Legacy offline-only Milestones/Reminders: **remove/replace** to match current Firebase app.

## Current inventory findings
- Firebase has **31 files not present in offline**, including:
  - Screens: `activity_grid_screen.dart`, `activity_streak_history_screen.dart`, `crash_log_screen.dart`, `day_planner_screen.dart`, `permission_screen.dart`, `transaction_detail_screen.dart`
  - Services: `data_export_service.dart`, `day_plan_service.dart`, `journal_logger.dart`, `notification_transaction_service.dart`, `pomodoro_history_service.dart`
  - Widgets: `activity_streak_card.dart`, `app_text_field.dart`, `budget_details_sheet.dart`, `check_in_card.dart`, `check_in_history_sheet.dart`, `history_item_card.dart`, `party_celebration_overlay.dart`, `pause_activity_sheet.dart`, `restart_activity_sheet.dart`, `session_detail_card.dart`
  - Core/modules/overlay: `core_services.dart`, `core_ui.dart`, `app_module.dart`, `expenses_module.dart`, `notes_module.dart`, `pomodoro_module.dart`, `module_registry.dart`, `global_overlay_registry.dart`
  - Model/controller: `day_plan_item.dart`, `day_planner_controller.dart`
- Offline has **18 files not in Firebase**. Remove/replace legacy Milestone/Reminder files after migration:
  - `milestones_controller.dart`, `reminders_controller.dart`, `milestone.dart`, `upcoming_reminder.dart`, `activity_reminder_screen.dart`, `add_milestone_task_screen.dart`, `milestones_screen.dart`, `milestone_service.dart`, `activity_burnup_chart.dart`, `focus_timer_sheet.dart`, `milestone_section.dart`, `task_card.dart`
  - Keep/adapt offline infrastructure: `database_service.dart`, `hive_service.dart`, `date_utils.dart`, `db_utils.dart`, `hive_utils.dart`, `id_utils.dart`
- **98 common files** need component-by-component parity audit because many already exist in both apps but use different backends/styles.

## Target storage mapping
Firestore collection → offline storage:

| Firebase source | Offline target |
|---|---|
| `activities` | SQLite `activities` |
| `tasks` | SQLite `tasks` |
| `checkins` | SQLite `check_ins` |
| `budgets` | SQLite `budgets` |
| `transactions` | SQLite `transactions` |
| `metadata/budget_settings` | SQLite `budget_settings` |
| `notes` | Hive `notes` box |
| `water_logs` | Hive `water_logs` box |
| `metadata/water_settings` | Hive `water_settings` box |
| `pomodoro_sessions` | **New SQLite `pomodoro_sessions`** |
| `day_plans` | **New SQLite `day_plans`** |
| `profile/default_user` | **New SQLite `user_profile` / settings** |
| CacheService preferences | **New SQLite `app_settings`** |
| Drive sync state | **New SQLite `sync_metadata`** |

## New/changed tables, entities, models
Create SQLite schema **v7** with non-destructive upgrades from v6. Do not drop existing tables.

New tables:
- `pomodoro_sessions(id, activityId, activityName, symbol, durationMinutes, status, startedAt, completedAt, updatedAt)`
- `day_plans(id, title, date, scheduledTime, activityId, taskId, completed, notes, createdAt, updatedAt)`
- `user_profile(id='default_user', name, email, photoUrl, createdAt, updatedAt)`
- `app_settings(key PRIMARY KEY, value)`
- `sync_metadata(key PRIMARY KEY, value)`

Indexes:
- `check_ins(activityId, timestamp)`
- `tasks(activityId, timestamp)`
- `transactions(budgetId, expenseDate)`
- `pomodoro_sessions(startedAt DESC)`
- `day_plans(date)`

Models/entities to add/adapt:
- Add `DayPlanItem` from Firebase, with `toMap/fromMap/toJson/fromJson`.
- Add `FocusSession` / `PomodoroSessionRecord` entity for `pomodoro_sessions`, replacing Firestore-only record.
- Add/adapt `UserProfile` and settings/sync-state models from `study_log` patterns.
- Adapt `Activity`, `Task/SubTask`, `CheckIn`, `Budget`, `Transaction`, `NoteEntity`, `WaterLogEntry`, `WaterSettings` to support both SQLite/Hive maps and JSON backup.
- Remove `Milestone` and `UpcomingReminder` after usages are migrated.

## Phase 0 — Baseline and migration matrix
- Create branch/backup point before changes.
- Build a file-by-file matrix for all Firebase, offline, and relevant `study_log` files: copy, adapt, create, keep, or remove.
- Capture screenshots/flows for every Firebase screen and menu.
- Inventory every Firebase service method and Firestore query; map each to SQLite/Hive repository method.
- Inventory every settings/menu option from Firebase drawer/profile/settings screens and from `study_log` Settings.
- Preserve existing offline v6 SQLite data and Hive boxes; test upgrade path before feature work.

Exit criteria: signed-off matrix, schema diff, menu/settings inventory, rollback plan.

## Phase 1 — Dependencies, core, theme, shared components
- Align `log_app_offline/pubspec.yaml` dependencies from Firebase/`study_log` as needed:
  - `google_sign_in`, `googleapis`, `http`, `file_picker`
  - Notification/package versions only where behavior requires alignment.
  - Add `flutter_notification_listener` if Firebase-parity automatic transaction capture is required.
- Copy/adapt Firebase core layers:
  - `core/core_services.dart`, `core/core_ui.dart`
  - `modules/app_module.dart`, `module_registry.dart`
  - `overlay/global_overlay_registry.dart`
- Copy/adapt shared style system:
  - `app_theme.dart`, `app_spacers.dart`, `responsive.dart`
  - `full_screen_page.dart`, app buttons, popup menus, toasts, empty states, binary toggles, text fields, title inputs/dropdowns, premium FAB, provider, icons, tooltip, glow blob, glass modal.
- Audit all 98 common files for style parity; do not blindly overwrite offline logic where SQLite/Hive adaptation is required.

Exit criteria: shared UI compiles, theme/black-white/dark parity checked, no Firebase imports in shared UI.

## Phase 2 — Offline data layer
- Upgrade `DatabaseService` to schema v7:
  - Keep existing tables: `activities`, `tasks`, `check_ins`, `budgets`, `transactions`, `budget_settings`.
  - Add `pomodoro_sessions`, `day_plans`, `user_profile`, `app_settings`, `sync_metadata`, and indexes above.
  - Replace destructive old-version upgrade behavior with data-preserving migrations.
- Add SQLite/Hive repository/stream pattern:
  - Since SQLite has no live Firestore-style snapshots, services emit updated lists through broadcast invalidation streams after writes.
  - Preserve existing public service APIs where possible so screens change minimally.
- Adapt services:
  - `ActivityService`, `CheckInService`, `BudgetService`, `NoteService`, `WaterService`
  - Add/adapt `DayPlanService`, `PomodoroHistoryService`, `DataExportService`, `JournalLogger`, `NotificationTransactionService`, `CacheService`, `CrashReportingService`
  - Replace every `FirebaseFirestore.instance.collection(...)`, `snapshots()`, `toFirestore()`, and `fromFirestore()` usage with offline equivalents.
- Add unit tests for model map/JSON round-trips and migration from v6 sample data.

Exit criteria: all CRUD exercised offline, streams refresh UI, existing v6 data survives upgrade.

## Phase 3 — Copy Firebase-only screens, widgets, controllers
Copy/adapt these Firebase-only components into offline:
- Screens: Activity Grid, Activity Streak History, Crash Log, Day Planner, Permission, Transaction Detail.
- Widgets: Activity Streak Card, App Text Field, Budget Details Sheet, Check-In Card, Check-In History Sheet, History Item Card, Party Celebration Overlay, Pause Activity Sheet, Restart Activity Sheet, Session Detail Card.
- Controller/service: Day Planner Controller and Day Plan Service.
- Adapt direct Firestore queries inside copied screens/widgets to offline services, especially Activity Grid check-ins by month.

Exit criteria: every Firebase-only screen reachable from navigation/menus and backed by offline data.

## Phase 4 — Screen-by-screen parity for common screens
Audit and migrate each common screen/component group:
- App shell: splash, main navigation, dashboard, log screen.
- Activities: track activities, add/edit activity, activity details, calendar scheduler, check-in sheets/cards, activity graphs/heatmap/chip/bar graph.
- Pomodoro: ready, timer, activities/history, focus timer logic, streak card, session detail.
- Budget: budget list, add/edit budget with separated collapsible sections, transaction detail, budget graphs/progress/details, categories, payment modes, manage budgets, transaction filter, category breakdown.
- Notes: notes list/editor/options.
- Water: water log screen/sheet/service/settings.
- Utilities: drawer/profile, edit profile, theme selection, manage notifications, manage quick actions, permission screen.

For each screen, verify:
- Same layout, spacing, colors, typography, icons, animations, empty/loading/error states.
- Same menu actions, popups, sheets, dialogs, snackbars, back behavior.
- Same business rules, validation, date/time handling, sorting, filtering, streaks, calculations.

Exit criteria: parity checklist signed off per screen.

## Phase 5 — Settings and menu options
Create one offline Settings/Profile experience combining Firebase options and `study_log` settings structure.

From Firebase/main navigation/profile drawer, copy:
- Profile drawer and Edit Profile sheet.
- Theme Selection / ThemeController.
- Manage Notifications.
- Manage Quick Actions.
- Manage Budgets.
- Crash Log.
- Permission/onboarding flows.
- Data export action.

From `study_log` Settings, copy/adapt:
- Preferences: Appearance with Light/Dark/System and badge label.
- Notifications entry.
- Design System entry if retained as a diagnostics/reference screen.
- Cloud Backup & Sync card.
- Local Backup & Restore: Export Backup, Import Backup.
- Account & Data actions: sign out, delete Drive backup, delete local data/account flows as applicable.
- Confirmation dialogs for restore, sign-out, delete backup/data.

Exit criteria: every Firebase and `study_log` settings/menu option exists in offline or is explicitly marked intentionally omitted with reason.

## Phase 6 — Google Drive save/restore from `study_log`
Copy/adapt from `study_log`:
- `google_auth_service.dart`
- `google_drive_service.dart`
- `database_backup_service.dart`
- `cloud_sync_controller.dart`
- `google_sync_progress_dialog.dart`, confirmation dialogs, settings cloud card.

Adaptations required:
- Create/register a **new Android OAuth client** for `log_app_offline` package name + SHA-1; do not reuse `study_log`’s hardcoded package/SHA assumptions.
- Replace risky hardcoded client IDs with app-specific config.
- Drive file name: `log_app_backup.json` in Drive `appDataFolder`.
- Backup payload version 1 must include:
  - SQLite: activities, tasks, check_ins, budgets, transactions, budget_settings, pomodoro_sessions, day_plans, user_profile, app_settings, sync_metadata.
  - Hive: notes, water_logs, water_settings.
  - Metadata: exportedAt, schemaVersion, backupVersion, active account email.
- Restore must be transactional: validate payload, back up current state in memory/temp, replace SQLite and Hive contents, refresh all streams/controllers, roll back on failure where feasible.
- Copy full sync behavior:
  - Silent sign-in on startup.
  - Account isolation on account switch: restore incoming account backup or clear previous account data.
  - Debounced auto-backup after DB changes.
  - Flush pending backup on app pause/logout.
  - Manual Back Up to Drive, Restore from Drive, last-backup timestamp, delete backup.
  - Local JSON export/import using FilePicker.
- Add tests for backup JSON round-trip and restore-into-empty-database.

Exit criteria: fresh install can sign in, restore Drive backup, edit data, auto-backup, sign out/in with another account without data leakage.

## Phase 7 — Notifications, permissions, background behavior
- Copy/adapt Firebase notification scheduling, activity notification sync, water reminders, budget alerts, Pomodoro notifications/completion behavior.
- Port Permission Screen and runtime permission requests.
- Add/resolve AndroidManifest entries, notification receivers, boot/background behavior, exact-alarm handling.
- Adapt notification transaction capture to offline BudgetService.
- Verify notification tap deep links return to correct activity/budget/note screens.

Exit criteria: reminders fire after reboot/app restart; permission denial paths are handled.

## Phase 8 — Remove legacy offline-only features
After Firebase parity is reached, remove/replace offline-only legacy items:
- Milestones controller/model/service/screens/widgets.
- Activity Reminder screen and Upcoming Reminder model if superseded by Firebase reminder/activity flows.
- Recovery of any still-needed utility logic into new services before deletion.
- Remove obsolete imports/routes/menu entries and Hive/SQLite leftovers only after backup compatibility is confirmed.

Exit criteria: no dead routes, no unresolved references to removed milestones/reminders.

## Phase 9 — QA, migration safety, release readiness
- Run model/backup/migration unit tests.
- Manual device matrix:
  - Fresh install.
  - Upgrade from existing offline v6 data.
  - Offline-only usage with airplane mode.
  - Drive backup/restore on same account.
  - Account switch A → B → A.
  - Local JSON export/import.
  - Notification scheduling and reboot persistence.
  - Pomodoro 2-minute history threshold, weekly streak, Ready preferences persistence.
  - Activity Grid default view showing only one future date.
  - Budget/Transaction, Notes, Water, Day Planner CRUD.
- Compare final screenshots/flows against Firebase for every screen/menu.
- Run Flutter analyze/build only when explicitly authorized for this phase/project.

Exit criteria: parity checklist complete, backup/restore verified, no Firebase dependencies remain in `log_app_offline` unless intentionally retained for Drive auth only.

## Open implementation notes
- “study_app” is interpreted as the existing `study_log` project.
- Drive backup must not include secrets/tokens; only app data/settings.
- Existing destructive upgrade behavior in offline `DatabaseService` for very old versions must be replaced before schema v7 work begins.
- If notification-listener parity is desired, treat it as a separate permission-heavy subphase because it is not currently in offline dependencies.
