import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AppUsageInfo {
  final String packageName;
  final String appName;
  final int totalMinutes;
  final DateTime lastTimeUsed;

  const AppUsageInfo({
    required this.packageName,
    required this.appName,
    required this.totalMinutes,
    required this.lastTimeUsed,
  });
}

class AppUsageService {
  static const MethodChannel _channel =
      MethodChannel('com.pradeepapp.log/app_usage');

  static bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> hasUsagePermission() async {
    if (!_isAndroid) return false;
    try {
      final result = await _channel.invokeMethod<bool>('hasUsagePermission');
      return result ?? false;
    } catch (e) {
      debugPrint('AppUsageService.hasUsagePermission error: $e');
      return false;
    }
  }

  static Future<void> openUsageSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('openUsageSettings');
    } catch (e) {
      debugPrint('AppUsageService.openUsageSettings error: $e');
    }
  }

  static Future<List<AppUsageInfo>> getTodayAppUsage() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    return getAppUsage(startOfDay, now);
  }

  static Future<List<AppUsageInfo>> getAppUsage(
    DateTime start,
    DateTime end,
  ) async {
    if (!_isAndroid) return const [];
    try {
      final raw = await _channel.invokeListMethod<dynamic>('getAppUsage', {
        'startMs': start.millisecondsSinceEpoch,
        'endMs': end.millisecondsSinceEpoch,
      });
      if (raw == null) return const [];
      return raw.whereType<Map>().map((item) {
        final map = Map<String, dynamic>.from(item);
        final lastUsedMs = (map['lastTimeUsedMs'] as num?)?.toInt() ?? 0;
        return AppUsageInfo(
          packageName: map['packageName'] as String? ?? '',
          appName: map['appName'] as String? ?? 'Unknown App',
          totalMinutes: (map['totalMinutes'] as num?)?.toInt() ?? 0,
          lastTimeUsed: lastUsedMs > 0
              ? DateTime.fromMillisecondsSinceEpoch(lastUsedMs)
              : end,
        );
      }).toList();
    } catch (e) {
      debugPrint('AppUsageService.getAppUsage error: $e');
      return const [];
    }
  }
}
