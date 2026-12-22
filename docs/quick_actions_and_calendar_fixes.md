# Quick Actions & Calendar Fixes (Offline Port)

Port of the `log_app_firebase` quick-action upgrades and calendar audit fixes to
`log_app_offline`, adapted to SQLite/Hive storage.

- Project: `log_app_offline`
- Date: 2026-12-19
- Verification: `dart analyze` on all touched files (no errors)

## Plan

1. **Quick actions** - data-driven icons, alternating icon/data, progress rings,
   home bottom spacer.
2. **Calendar audit fixes** - 10 issues (cross-date deletion, immutable history,
   windowed reads, skipped days, date limits, untimed items, duplicate task docs,
   duplicate check-ins, retry, overnight ranges).
3. **Docs** - this file.

Storage adaptations:
- Firestore collections -> SQLite tables (`check_ins`, `tasks`, `activities`) and
  Hive boxes (water).
- `dateKey` (Firebase) was not needed offline: `timestamp` is an INTEGER column, so
  day scoping uses `timestamp >= dayStart AND timestamp < dayEnd`.
- Points/name/symbol snapshots required a schema bump (v7 -> v8) adding
  `pointsAwarded`, `activityName`, `symbol` to `check_ins`.

---

## Part A - Quick Actions

**File:** `lib/widgets/dashboard_quick_actions.dart`, `lib/screens/dashboard_screen.dart`

- Expense icon shows today's expense total from `BudgetService.getTransactionsStream()`
  (validated, positive amounts, today's `expenseDate`), compact `₹450` / `₹1.2k`.
- Water icon shows today's intake from `WaterService.getWaterLogsStream()` plus a
  rounded-rect progress ring toward the daily goal from `getWaterSettingsStream()`.
- Focus icon shows today's focused minutes from
  `PomodoroHistoryService.watchSessionsList()` (completed sessions only).
- Day Planner icon shows `done/total` with a progress ring, fed from
  `DashboardController` (priority-placed activities + custom tasks).
- Icons show first, then data; every 1.5 s one random action briefly flips back to
  its icon (never two at once).
- Home page keeps a bottom spacer sized to the nav bar
  (`68 + safe area + 24`).

---

## Part B - Calendar Fixes

### 1. Cross-date check-in deletion

**Problem:** Unchecking yesterday's subtask deleted check-ins for the same subtask
on every other day (and created new ones stamped with `DateTime.now()`).

**Fix:** `_upsertCheckIn` / `_deleteCheckInsForSubTask` in
`ActivityService` are now scoped to the task's calendar day via timestamp range
queries. `updateTask`, `toggleTask`, `deleteTask`, and `createTask` pass the task
date, and new check-ins use the task's date with the current clock time.

**Files:** `lib/services/activity_service.dart`

### 2. Immutable history

**Problem:** Past days changed or disappeared when activities were deactivated
(automatic after `endDate`) or edited.

**Fix:**
- The calendar loads all activities (`getActivitiesStream`) instead of only active
  ones; scheduling still requires `isActive`.
- Past dates show an activity whenever a task or check-in exists that day,
  regardless of the current schedule.
- Deleted activities render from stored records ("Unknown activity" fallback).
- Check-ins snapshot `pointsAwarded`, `activityName`, and `symbol`; stars prefer the
  snapshot with a fallback to current points for legacy rows.

**Files:** `lib/controllers/calendar_scheduler_controller.dart`,
`lib/models/check_in.dart`, `lib/services/check_in_service.dart`,
`lib/services/activity_service.dart`, `lib/services/database_service.dart`

### 3. Windowed reads and per-day cache

**Problem:** The calendar queried the current week only (so older selected months
were empty), and every day cell recomputed events on every build.

**Fix:**
- Tasks and check-ins are queried for the selected month +/- one month
  (`getTasksStreamForRange`, `getCheckInsStreamForRange`) and resubscribed when the
  window changes.
- Per-day event results are cached and invalidated on data changes.

**Known limitation:** the header diamond total reflects the loaded window.

### 4. Skipped days

Skipped days are excluded from ring and star math and drawn with an amber ring
(`TimelineEvent.isSkipped`, `isDateFullySkipped`).

### 5. Date-range limits

The `[now-3, now+1]` month window is now enforced in the weekly row as well as the
expanded month view (`DateCell.isTapBlocked`).

### 6. Untimed items

`TimelineEvent.isTimed` keeps untimed activities/subtasks in rings and stars while
excluding them from the timeline and slot layout.

### 7. Deterministic task document

`_taskDocForDay` picks the newest task doc, then the one with the most subtasks.

### 8. Duplicate generic check-in

Removed the trailing generic check-in write in `_handleTodayCheckIn`
(`activity_check_in_sheet.dart`); per-subtask check-ins already cover it.

### 9. Stream error recovery

Errors reset the subscribed window; `retry()` re-creates listeners and the calendar
shows an error state with a Retry button.

### 10. Overnight time ranges

`_splitTimeRange` splits ranges like `23:00-01:00` at midnight into two events with
unique ids; equal start/end is treated as one hour.

---

## Follow-ups

- Global diamond total needs persisted per-day summaries.
- Legacy check-ins keep current-activity points until re-logged.
- Pomodoro callers inherit the date-scoped `updateTask` behavior.
