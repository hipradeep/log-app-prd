import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../models/water_log_entry.dart';
import '../services/water_service.dart';
import '../services/home_widget_service.dart';
import '../services/notification_service.dart';
import '../services/service_locator.dart';

class WaterLogController extends ChangeNotifier {
  final WaterService _waterService = getIt<WaterService>();

  StreamSubscription<List<WaterLogEntry>>? _logsSub;
  StreamSubscription<WaterSettings>? _settingsSub;

  List<WaterLogEntry> _logs = [];
  WaterSettings _settings = WaterSettings();
  bool _isLoadingLogs = true;
  bool _isLoadingSettings = true;
  String? _errorMessage;

  // Getters
  List<WaterLogEntry> get logs => _logs;
  WaterSettings get settings => _settings;
  bool get isLoading => _isLoadingLogs || _isLoadingSettings;
  String? get errorMessage => _errorMessage;

  // Constructor
  WaterLogController() {
    _initStreams();
  }

  void _initStreams() {
    _isLoadingLogs = true;
    _isLoadingSettings = true;
    notifyListeners();

    // Subscribe to logs stream
    _logsSub = _waterService.getWaterLogsStream().listen(
      (logsData) {
        _logs = logsData;
        _isLoadingLogs = false;
        _errorMessage = null;
        _syncWaterWidget();
        notifyListeners();
      },
      onError: (error) {
        _isLoadingLogs = false;
        _errorMessage = error.toString();
        notifyListeners();
      },
    );

    // Subscribe to settings stream
    _settingsSub = _waterService.getWaterSettingsStream().listen(
      (settingsData) {
        _settings = settingsData;
        _isLoadingSettings = false;
        _errorMessage = null;

        // Reminder scheduling is handled by WaterNotificationSync.
        _syncWaterWidget();
        notifyListeners();
      },
      onError: (error) {
        _isLoadingSettings = false;
        _errorMessage = error.toString();
        notifyListeners();
      },
    );
  }

  @override
  void dispose() {
    _logsSub?.cancel();
    _settingsSub?.cancel();
    super.dispose();
  }

  void _syncWaterWidget() {
    if (_isLoadingLogs || _isLoadingSettings) return;
    HomeWidgetService.updateWaterLog(
      todayMl: todayTotal.round(),
      dailyGoalMl: _settings.dailyGoal.round(),
    );
  }

  // ==================== COMPUTED PROPERTIES ====================

  // Calculate today's total intake in ml
  double get todayTotal {
    final now = DateTime.now();
    double total = 0.0;
    for (final entry in _logs) {
      if (entry.timestamp.year == now.year &&
          entry.timestamp.month == now.month &&
          entry.timestamp.day == now.day) {
        total += entry.amount;
      }
    }
    return total;
  }

  // Calculate today's progress percentage (0.0 to 1.0)
  double get todayProgress {
    if (_settings.dailyGoal <= 0.0) return 0.0;
    final progress = todayTotal / _settings.dailyGoal;
    return progress.clamp(0.0, 1.0);
  }

  // Group logs by date for the History tab
  Map<String, List<WaterLogEntry>> get groupedLogs {
    final Map<String, List<WaterLogEntry>> grouped = {};
    for (final entry in _logs) {
      final label = _getFormattedDateLabel(entry.timestamp);
      if (!grouped.containsKey(label)) {
        grouped[label] = [];
      }
      grouped[label]!.add(entry);
    }
    return grouped;
  }

  // Daily totals map to check if goals were met on specific days
  Map<String, double> get dailyTotals {
    final Map<String, double> totals = {};
    for (final entry in _logs) {
      final key = DateFormat('yyyy-MM-dd').format(entry.timestamp);
      totals[key] = (totals[key] ?? 0.0) + entry.amount;
    }
    return totals;
  }

  String _getFormattedDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final entryDate = DateTime(date.year, date.month, date.day);

    if (entryDate == today) return 'Today';
    if (entryDate == yesterday) return 'Yesterday';
    
    return DateFormat('MMMM d, yyyy').format(date);
  }

  // ==================== ACTIONS ====================

  Future<void> addIntake(double amount) async {
    try {
      await _waterService.addWaterLog(amount);
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteIntake(String id) async {
    try {
      await _waterService.deleteWaterLog(id);
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteLastIntakeToday() async {
    try {
      final now = DateTime.now();
      final todayLogs = _logs.where((entry) =>
          entry.timestamp.year == now.year &&
          entry.timestamp.month == now.month &&
          entry.timestamp.day == now.day
      ).toList();

      if (todayLogs.isEmpty) return;

      todayLogs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      await deleteIntake(todayLogs.first.id);
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> updateGoal(double newGoal) async {
    try {
      final updated = _settings.copyWith(dailyGoal: newGoal);
      await _waterService.updateWaterSettings(updated);
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> toggleNotifications(bool enabled) async {
    try {
      final updated = _settings.copyWith(notificationsEnabled: enabled);
      await _waterService.updateWaterSettings(updated);
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> addReminderTime(String time) async {
    try {
      if (_settings.reminderTimes.contains(time)) return;
      final updatedTimes = List<String>.from(_settings.reminderTimes)..add(time);
      _sortTimes(updatedTimes);
      final updated = _settings.copyWith(
        reminderTimes: updatedTimes,
      );
      await _waterService.updateWaterSettings(updated);
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> removeReminderTime(String time) async {
    try {
      final updatedTimes = List<String>.from(_settings.reminderTimes)..remove(time);
      final updated = _settings.copyWith(
        reminderTimes: updatedTimes,
      );
      await _waterService.updateWaterSettings(updated);
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  Future<void> updateHourlyInterval(int interval) async {
    try {
      final updated = _settings.copyWith(
        hourlyInterval: interval,
      );
      await _waterService.updateWaterSettings(updated);
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
      rethrow;
    }
  }

  void _sortTimes(List<String> timesList) {
    timesList.sort((a, b) {
      final timeA = NotificationService.parseTimeString(a);
      final timeB = NotificationService.parseTimeString(b);
      return timeA.hour == timeB.hour
          ? timeA.minute.compareTo(timeB.minute)
          : timeA.hour.compareTo(timeB.hour);
    });
  }
}
