import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../models/water_log_entry.dart';
import 'cache_service.dart';
import 'notification_service.dart';
import 'service_locator.dart';
import 'water_service.dart';

/// Keeps scheduled water reminders in sync with the stored settings,
/// independent of whether the water screens are open.
class WaterNotificationSync {
  static StreamSubscription<WaterSettings>? _settingsSub;
  static WaterSettings _settings = WaterSettings();
  static bool _hasSettings = false;
  static Future<void> _syncChain = Future<void>.value();

  static void init() {
    _settingsSub?.cancel();
    _settingsSub = getIt<WaterService>().getWaterSettingsStream().listen(
      (settings) {
        _settings = settings;
        _hasSettings = true;
        _sync();
      },
      onError: (Object error) {
        debugPrint('WaterNotificationSync settings stream error: $error');
      },
    );
  }

  static void dispose() {
    _settingsSub?.cancel();
    _settingsSub = null;
    _hasSettings = false;
  }

  /// Serializes syncs so rapid settings changes can't interleave.
  static void _sync() {
    _syncChain = _syncChain.then((_) => _syncInternal()).catchError(
      (Object error, StackTrace stackTrace) {
        debugPrint('WaterNotificationSync error: $error\n$stackTrace');
      },
    );
  }

  static Future<void> _syncInternal() async {
    if (!_hasSettings) return;
    await _apply(
      enabled: _settings.notificationsEnabled,
      times: activeTimesFor(_settings),
    );
  }

  /// All reminder times for [settings], de-duplicated by hour:minute.
  static List<String> activeTimesFor(WaterSettings settings) {
    final seenKeys = <String>{};
    final times = <String>[];

    void add(String raw) {
      final key = _timeKey(raw);
      if (seenKeys.add(key)) times.add(raw);
    }

    settings.reminderTimes.forEach(add);
    if (settings.hourlyInterval > 0) {
      final now = DateTime.now();
      for (int hour = 8; hour <= 20; hour += settings.hourlyInterval) {
        add(DateFormat.jm().format(DateTime(now.year, now.month, now.day, hour, 0)));
      }
    }
    return times;
  }

  static String _timeKey(String time) {
    try {
      final parsed = NotificationService.parseTimeString(time);
      return '${parsed.hour}:${parsed.minute}';
    } catch (_) {
      return time;
    }
  }

  static int _idFor(String time) =>
      NotificationService.notificationIdFor('water_reminder_$time');

  static Future<void> _cancel(String time) async {
    await NotificationService.cancelNotification(_idFor(time));
    // Legacy hashCode-based id from older builds.
    await NotificationService.cancelNotification('water_reminder_$time'.hashCode.toSigned(31));
  }

  /// Reconciles the OS scheduler with the desired state using the cached list
  /// of currently scheduled times.
  static Future<void> _apply({required bool enabled, required List<String> times}) async {
    final cache = CacheService();
    final scheduled = (await cache.getWaterReminderTimes()).toSet();
    final desired = enabled ? times.toSet() : <String>{};

    for (final time in scheduled.difference(desired)) {
      await _cancel(time);
    }
    for (final time in desired.difference(scheduled)) {
      await NotificationService.cancelNotification(
        'water_reminder_$time'.hashCode.toSigned(31),
      );
      await NotificationService.scheduleDailyNotification(
        id: _idFor(time),
        title: 'Drink Water Reminder 💧',
        body: 'Time to drink some water and stay hydrated!',
        timeString: time,
        skipPermissionCheck: true,
      );
    }

    final scheduledList = scheduled.toList()..sort();
    final desiredList = desired.toList()..sort();
    if (!listEquals(scheduledList, desiredList)) {
      await cache.saveWaterReminderTimes(desiredList);
    }
  }
}
