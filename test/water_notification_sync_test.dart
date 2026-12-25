import 'package:flutter_test/flutter_test.dart';
import 'package:log/models/water_log_entry.dart';
import 'package:log/services/water_notification_sync.dart';

void main() {
  group('WaterNotificationSync.activeTimesFor', () {
    test('keeps custom reminder times when no interval is set', () {
      final settings = WaterSettings(
        reminderTimes: const ['08:00 AM', '12:00 PM'],
      );
      expect(
        WaterNotificationSync.activeTimesFor(settings),
        ['08:00 AM', '12:00 PM'],
      );
    });

    test('deduplicates the same minute expressed in different formats', () {
      final settings = WaterSettings(
        reminderTimes: const ['8:00 AM', '08:00'],
      );
      expect(WaterNotificationSync.activeTimesFor(settings), hasLength(1));
    });

    test('generates interval times from 08:00 through 20:00', () {
      final settings = WaterSettings(hourlyInterval: 6);
      expect(WaterNotificationSync.activeTimesFor(settings), hasLength(3));
    });
  });
}
