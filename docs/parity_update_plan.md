# Firebase → Offline Parity Update Plan

Goal: make `log_app_offline` match `log_app_firebase` in **design and logic for every page**, while keeping SQLite + Hive storage and Google Drive backup instead of Firestore.
Storage boundary only changes: Firestore calls become offline service calls; everything else (layout, spacing, colors, typography, animations, sheets, dialogs, validation, sorting, streaks) is copied verbatim.

---

## 0. Verified current state
- All 171 Firebase `lib/` files exist in offline; offline has 189 (extra data-layer/Drive backup files).
- SQLite schema v9 + extended backup payload are in place.
- Already ported: Fasting, Hour log, Udhar/Contacts, Water, Notes, Pomodoro, Budget, Dashboard, most of Activities, sticky-reminder/rules-secret sheets, platform integration (home widget, app usage, activity reminders, Pomodoro timer notification).
- `flutter analyze`: 0 errors (warning/info lints only).
- Baseline commit: `0f6f8e3 feat: sync firebase feature parity into offline app`.

---

## 1. Notification design & style (priority workstream)
Current measured divergence:
- `services/notification_service.dart`: Firebase 820 lines vs offline 760. Only two methods missing: `syncActivityReminders`, `cancelActivityReminders`.
- `screens/manage_notification_screen.dart`: Firebase 293 vs offline 255.
- Native notification resources missing in offline: `drawable/ic_timer.xml`, `drawable/ic_pause.xml`, `drawable/ic_cancel.xml`, `layout/notification_activity_reminder.xml` (and the matching drawable if present).

Tasks:
1. Copy missing native resources from `log_app_firebase/android/app/src/main/res` (`ic_timer`, `ic_pause`, `ic_cancel`, `notification_activity_reminder`).
2. Port `syncActivityReminders` and `cancelActivityReminders` into offline `NotificationService` (native `activity_reminder` channel is already wired in `MainActivity`).
3. Diff `NotificationService` channel/`AndroidNotificationDetails` configs (channel ids, importance, priority, actions, icons, sound/vibration) and align them; keep offline-only data hooks.
4. Diff and merge `manage_notification_screen.dart` for the Firebase design (preview cards, toggles, labels), preserving offline notification-scheduling calls.
5. Verify each notification surface renders with the Firebase style:
   - Pomodoro timer notification (custom `notification_timer` layout) — done.
   - Activity reminder notification (custom layout, tap deep-link via `activity_reminder_id`) — native done; confirm scheduling path.
   - Local notifications: water reminders, daily reminder, one-shot focus completion.
6. Audit notification payloads/deep links (`open_pomodoro`, `open_water_log`, activity ids) route to the correct screens.
7. Manifest audit for notification receivers/permissions (`POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`, `RECEIVE_BOOT_COMPLETED`, `PomodoroTimerActionReceiver`, `ActivityReminderReceiver`, `ActivityReminderBootReceiver`, flutter_local_notifications receivers).

---

## 2. Shared foundation sync
- Diff then merge (never blind-overwrite): `theme/app_theme.dart`, `core/core_ui.dart`, and shared widgets (`app_*`, `sheet_*`, `full_screen_page`, `glass_modal_sheet`, `glow_blob`, `expandable_description`).
- Keep offline `main_navigation_screen.dart` (Firebase design + Drive backup entries) and `core/core_services.dart` (offline data exports).

## 3. Calendar scheduler parity (deferred)
- Firebase screen needs controller members offline lacks: `retry`, `isDateFullySkipped(DateTime)`, `TimelineEvent.isTimed`.
- Port Firebase logic onto the offline SQLite calendar controller (last good offline version is at `HEAD`).

## 4. Parity audit of intentionally-kept offline files
- `activity_service`, `check_in_service`, `budget_service`, `note_service`, `water_service`, `day_plan_service`, `pomodoro_history_service`, `settings_service`, `cache_service`, `pomodoro_manager`, `calendar_scheduler_controller`.
- Reconcile only where Firebase logic diverges.

## 5. Module registration decision
- Modules (`notes`, `expenses`, `pomodoro`) now exist and compile. Offline also registers the same services in `service_locator.dart`, so registering modules too would double-register.
- Decide: keep modules as reference files, or move registrations into modules and call `ModuleRegistry.register(...)` from `main.dart`.

## 6. QA and release
- Full `flutter analyze` → fix → target 0 errors.
- Device matrix: fresh install; v8→v9 upgrade preserving data; airplane mode; Drive backup/restore; account switch A→B→A; local JSON import/export; home-widget taps; activity reminders after reboot; Pomodoro notification actions; notification deep links; CRUD on every feature.
- Final `flutter build apk` with the self-healing analyze→fix→build loop until green.

---

## Risks
- Overwriting common files already cost unrecoverable uncommitted edits once. Always back up to temp and diff before overwriting.
- `core_services`, `pomodoro_manager`, `calendar_scheduler_controller`, `notification_service` are re-mapped to SQLite/native, not plain copies.

## Open decisions
1. Modules: reference files vs module-system registration.
2. Calendar scheduler: re-derive Firebase logic now or defer.
3. Shared-foundation sync: proceed given possible wide cascade.
