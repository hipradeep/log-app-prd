import 'dart:async';
import 'dart:io';
import 'package:intl/intl.dart';
import '../models/activity.dart';
import '../models/check_in.dart';
import 'activity_service.dart';
import 'check_in_service.dart';
import 'cache_service.dart';
import 'notification_service.dart';

class ActivityNotificationSync {
  static StreamSubscription<List<Activity>>? _activitiesSub;
  static StreamSubscription<List<CheckIn>>? _checkInsSub;

  static List<Activity> _latestActivities = [];
  static List<CheckIn> _latestCheckIns = [];
  static bool _hasLoadedActivities = false;

  static Timer? _debounceTimer;
  static Completer<void>? _syncCompleter;
  static bool _isSyncing = false;

  static final ActivityService _activityService = ActivityService();
  static final CheckInService _checkInService = CheckInService();
  static final CacheService _cacheService = CacheService();


  static void init() {
    _activitiesSub?.cancel();
    _checkInsSub?.cancel();

    _activitiesSub = _activityService.getActivitiesStream().listen((activities) {
      _latestActivities = activities;
      _hasLoadedActivities = true;
      _sync();
    });

    _checkInsSub = _checkInService.getCheckInsStreamForCurrentWeek().listen((checkIns) {
      _latestCheckIns = checkIns;
      _sync();
    });
  }

  /// Cancel all subscriptions
  static void dispose() {
    _activitiesSub?.cancel();
    _checkInsSub?.cancel();
    _activitiesSub = null;
    _checkInsSub = null;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    final completer = _syncCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete();
    }
    _syncCompleter = null;
    _hasLoadedActivities = false;
  }

  /// Public entry point to force synchronizing notifications
  static Future<void> forceSync() async {
    await _sync();
  }

  /// Run the notification scheduling/cancellation logic with debouncing
  static Future<void> _sync() {
    _debounceTimer?.cancel();
    
    if (_syncCompleter == null || _syncCompleter!.isCompleted) {
      _syncCompleter = Completer<void>();
    }
    
    _debounceTimer = Timer(const Duration(milliseconds: 300), () async {
      // Never run two syncs at once: re-debounce if one is still in flight.
      if (_isSyncing) {
        _sync();
        return;
      }
      _isSyncing = true;
      try {
        await _syncInternal();
        if (_syncCompleter != null && !_syncCompleter!.isCompleted) {
          _syncCompleter!.complete();
        }
      } catch (e, stackTrace) {
        if (_syncCompleter != null && !_syncCompleter!.isCompleted) {
          _syncCompleter!.completeError(e, stackTrace);
        }
      } finally {
        _isSyncing = false;
      }
    });
    
    return _syncCompleter!.future;
  }

  static Future<void> _syncInternal() async {
    // Wait for the first activities snapshot: an empty list before data loads
    // must not wipe existing reminders.
    if (!_hasLoadedActivities) return;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // 1. Load and clean snoozes from cache
    final snoozes = await _cacheService.getSnoozedReminders();
    bool snoozesChanged = false;
    final Map<String, String> cleanSnoozes = {};
    snoozes.forEach((key, val) {
      try {
        final expiry = DateTime.parse(val);
        if (expiry.isAfter(now)) {
          cleanSnoozes[key] = val;
        } else {
          snoozesChanged = true;
        }
      } catch (_) {
        snoozesChanged = true;
      }
    });
    if (snoozesChanged) {
      await _cacheService.saveSnoozedReminders(cleanSnoozes);
    }

    // 2. Identify all activities that are active (isActive == true)
    final activeActivities = _latestActivities.where((a) => a.isActive).toList();

    // 3. Build map of notifications that SHOULD be scheduled
    final Map<String, _TargetNotification> targetNotifications = {};

    for (final activity in activeActivities) {
      if (activity.reminderEnabled == false) {
        continue;
      }

      // Check if activity runs today
      if (!activity.repeatDays.contains(today.weekday)) {
        continue;
      }

      // --- Activity Main Scheduled Reminder ---
      if (activity.scheduledTime != null && activity.scheduledTime!.isNotEmpty) {
        // Parse main activity schedule time to compare hours/minutes
        DateTime? mainParsedTime;
        try {
          mainParsedTime = NotificationService.parseTimeString(activity.scheduledTime!);
        } catch (_) {}

        // Check if there is any subtask reminder scheduled at the exact same hour and minute
        bool hasMatchingSubtaskTime = false;
        if (activity.trackingType == 'multiple' && activity.subTaskTemplates.isNotEmpty && mainParsedTime != null) {
          for (final template in activity.subTaskTemplates) {
            final parts = template.split('|');
            final timeStr = parts.length > 1 ? parts.last : null;
            if (timeStr != null && timeStr.isNotEmpty) {
              try {
                final subParsedTime = NotificationService.parseTimeString(timeStr);
                if (subParsedTime.hour == mainParsedTime.hour && subParsedTime.minute == mainParsedTime.minute) {
                  hasMatchingSubtaskTime = true;
                  break;
                }
              } catch (_) {}
            }
          }
        }

        if (!hasMatchingSubtaskTime) {
          final isCompleted = _isActivityCompletedToday(activity, today);
          final uniqueId = 'activity_${activity.id}';

          DateTime? finalDateTime;
          String? finalTimeString = activity.scheduledTime!;
          // A snooze must not re-arm a reminder that is already done for today.
          if (!isCompleted && cleanSnoozes.containsKey(uniqueId)) {
            finalDateTime = DateTime.parse(cleanSnoozes[uniqueId]!);
            finalTimeString = null;
          }

          targetNotifications[uniqueId] = _TargetNotification(
            uniqueId: uniqueId,
            title: activity.name,
            body: '',
            timeString: finalTimeString,
            dateTime: finalDateTime,
            forceTomorrow: isCompleted,
            activityId: activity.id,
            symbol: activity.symbolValue ?? '',
          );
        }
      }

      // --- Routine Subtasks Scheduled Reminders ---
      if (activity.trackingType == 'multiple' && activity.subTaskTemplates.isNotEmpty) {
        for (final template in activity.subTaskTemplates) {
          final parts = template.split('|');
          final subTaskTitle = parts.first;
          final timeStr = parts.length > 1 ? parts.last : null;

          if (timeStr != null && timeStr.isNotEmpty) {
            final isCompleted = _isSubTaskCompletedToday(activity, subTaskTitle, today);
            final uniqueId = 'subtask_${activity.id}_$subTaskTitle';

            DateTime? finalDateTime;
            String? finalTimeString = timeStr;
            // A snooze must not re-arm a reminder that is already done for today.
            if (!isCompleted && cleanSnoozes.containsKey(uniqueId)) {
              finalDateTime = DateTime.parse(cleanSnoozes[uniqueId]!);
              finalTimeString = null;
            }

            targetNotifications[uniqueId] = _TargetNotification(
              uniqueId: uniqueId,
              title: activity.name,
              body: subTaskTitle,
              timeString: finalTimeString,
              dateTime: finalDateTime,
              forceTomorrow: isCompleted,
              activityId: activity.id,
              symbol: activity.symbolValue ?? '',
            );
          }
        }
      }
    }

    // 3. Load previously scheduled IDs from cache
    final previouslyScheduledIds = await _cacheService.getScheduledActivityIds();
    final previouslyScheduledSet = previouslyScheduledIds.toSet();

    // 4. Cancel notifications that are no longer active/present
    for (final oldId in previouslyScheduledSet) {
      if (!targetNotifications.containsKey(oldId)) {
        await NotificationService.cancelNotification(
          NotificationService.notificationIdFor(oldId),
        );
        // Legacy hashCode-based ids from older builds.
        await NotificationService.cancelNotification(oldId.hashCode.toSigned(31));
        await NotificationService.cancelNotification(oldId.hashCode.toSigned(31) & 0x7FFFFFFF);
      }
    }

    // 5. Schedule/reschedule target notifications
    final bool useNative = Platform.isAndroid;
    final List<Map<String, dynamic>> nativeSchedules = [];

    for (final target in targetNotifications.values) {
      final int hashId = NotificationService.notificationIdFor(target.uniqueId);
      if (target.dateTime != null) {
        if (useNative) {
          nativeSchedules.add({
            'id': hashId,
            'title': target.title,
            'subtitle': target.body,
            'triggerAt': target.dateTime!.millisecondsSinceEpoch,
            'repeatDaily': false,
            'timeLabel': DateFormat.jm().format(target.dateTime!),
            'activityId': target.activityId,
            'symbol': target.symbol,
          });
        } else {
          await NotificationService.scheduleOneShotNotification(
            id: hashId,
            title: target.title,
            body: target.body,
            dateTime: target.dateTime!,
          );
        }
      } else {
        if (useNative) {
          final parsed = NotificationService.parseTimeString(target.timeString!);
          final now = DateTime.now();
          var triggerAt = DateTime(now.year, now.month, now.day, parsed.hour, parsed.minute);
          if (target.forceTomorrow || !triggerAt.isAfter(now)) {
            triggerAt = triggerAt.add(const Duration(days: 1));
          }
          nativeSchedules.add({
            'id': hashId,
            'title': target.title,
            'subtitle': target.body,
            'triggerAt': triggerAt.millisecondsSinceEpoch,
            'repeatDaily': true,
            'timeLabel': DateFormat.jm().format(triggerAt),
            'activityId': target.activityId,
            'symbol': target.symbol,
          });
        } else {
          await NotificationService.scheduleDailyNotification(
            id: hashId,
            title: target.title,
            body: target.body,
            timeString: target.timeString!,
            forceTomorrow: target.forceTomorrow,
          );
        }
      }
    }

    if (useNative) {
      // Cancel legacy flutter_local_notifications alarms once so reminders
      // are not delivered twice after switching to the native scheduler.
      for (final oldId in previouslyScheduledSet) {
        await NotificationService.cancelNotification(oldId.hashCode.toSigned(31));
        await NotificationService.cancelNotification(oldId.hashCode.toSigned(31) & 0x7FFFFFFF);
      }
      await NotificationService.syncActivityReminders(nativeSchedules);
    }

    // 6. Save current target notification IDs to cache
    await _cacheService.saveScheduledActivityIds(targetNotifications.keys.toList());
  }

  // ==================== HELPERS ====================

  static bool _isToday(DateTime date, DateTime today) {
    return date.year == today.year && date.month == today.month && date.day == today.day;
  }

  static bool _isSkippedToday(Activity activity, DateTime today) {
    return _latestCheckIns.any((c) =>
        _isToday(c.timestamp, today) &&
        c.activityId == activity.id &&
        c.skipped == true);
  }

  /// True when the activity is done for today (completed or skipped) so the
  /// upcoming reminder is pushed to tomorrow instead of firing today.
  static bool _isActivityCompletedToday(Activity activity, DateTime today) {
    // Skipping an activity cancels all of its reminders for the day.
    if (_isSkippedToday(activity, today)) return true;

    final checkedToday = _latestCheckIns.where((c) =>
        _isToday(c.timestamp, today) &&
        c.activityId == activity.id &&
        c.checked &&
        !c.skipped);

    final required = activity.targetCount > 0 ? activity.targetCount : 1;
    if (activity.trackingType == 'multiple') {
      final doneSubtasks = checkedToday
          .map((c) => c.subTaskName)
          .whereType<String>()
          .toSet()
          .length;
      return doneSubtasks >= required;
    }

    final done = checkedToday.where((c) => c.subTaskName == null).length;
    return done >= required;
  }

  /// True when the subtask is completed or its activity was skipped today.
  static bool _isSubTaskCompletedToday(Activity activity, String subTaskTitle, DateTime today) {
    // Skipping the activity cancels its subtask reminders too.
    if (_isSkippedToday(activity, today)) return true;

    return _latestCheckIns.any((c) =>
        _isToday(c.timestamp, today) &&
        c.activityId == activity.id &&
        c.checked &&
        !c.skipped &&
        c.subTaskName == subTaskTitle);
  }
}

class _TargetNotification {
  final String uniqueId;
  final String title;
  final String body;
  final String? timeString;
  final DateTime? dateTime;
  final bool forceTomorrow;
  final String activityId;
  final String symbol;

  _TargetNotification({
    required this.uniqueId,
    required this.title,
    required this.body,
    this.timeString,
    this.dateTime,
    required this.forceTomorrow,
    required this.activityId,
    this.symbol = '',
  });
}
