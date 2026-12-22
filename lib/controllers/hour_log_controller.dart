import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/hour_log_entry.dart';
import '../services/hour_log_service.dart';
import '../services/pomodoro_history_service.dart';
import '../services/service_locator.dart';

/// Aggregates persisted hour logs with pomodoro focus sessions into a single
/// timeline and exposes pre-computed summaries for the UI.
class HourLogController extends ChangeNotifier {
  final HourLogService _hourLogService = getIt<HourLogService>();

  static const List<String> defaultLabels = [
    'Study',
    'Scroll',
    'Work',
    'Reading',
    'YouTube',
    'Instagram',
  ];

  static const List<String> manualSuggestions = ['Study', 'Work', 'Reading'];

  static const List<String> appUsageSuggestions = [
    'Scroll',
    'YouTube',
    'Instagram',
  ];

  StreamSubscription<List<HourLogEntry>>? _logsSub;
  StreamSubscription<List<PomodoroSessionRecord>>? _focusSub;

  List<HourLogEntry> _storedLogs = const [];
  List<HourLogEntry> _focusEntries = const [];

  List<HourLogEntry> _logs = const [];
  List<HourLogEntry> _filteredLogs = const [];
  List<HourLogEntry> _todayLogs = const [];
  List<HourLogEntry> _recentLogs = const [];
  List<String> _recentLabels = const [...defaultLabels];

  String _selectedSource = 'all';
  bool _isLoading = true;
  String? _errorMessage;

  int _todayTotalMinutes = 0;
  Map<String, int> _todayMinutesByLabel = const {};
  Map<String, int> _todayMinutesBySource = const {};
  Map<String, int> _todayMinutesByPill = const {};

  bool _isDisposed = false;

  List<HourLogEntry> get logs => _logs;
  List<HourLogEntry> get filteredLogs => _filteredLogs;
  List<HourLogEntry> get todayLogs => _todayLogs;
  List<HourLogEntry> get recentLogs => _recentLogs;
  List<String> get recentLabels => _recentLabels;
  String get selectedSource => _selectedSource;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  int get todayTotalMinutes => _todayTotalMinutes;
  double get todayTotalHours => _todayTotalMinutes / 60.0;
  Map<String, int> get todayMinutesByLabel => _todayMinutesByLabel;
  Map<String, int> get todayMinutesBySource => _todayMinutesBySource;
  Map<String, int> get todayMinutesByPill => _todayMinutesByPill;

  HourLogController() {
    _initStreams();
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  void _initStreams() {
    _logsSub = _hourLogService.getHourLogsStream().listen(
      (data) {
        _storedLogs = data;
        _isLoading = false;
        _errorMessage = null;
        _rebuild();
      },
      onError: (Object error) {
        _isLoading = false;
        _errorMessage = error.toString();
        _safeNotify();
      },
    );

    final DateTime since =
        DateTime.now().subtract(const Duration(days: 365));
    _focusSub = PomodoroHistoryService.watchSessionsSince(since).listen(
      (sessions) {
        _focusEntries = sessions
            .where((s) => s.status == 'completed')
            .map(_focusEntryFromSession)
            .toList(growable: false);
        _rebuild();
      },
      onError: (Object error) {
        _errorMessage = error.toString();
        _safeNotify();
      },
    );
  }

  static HourLogEntry _focusEntryFromSession(PomodoroSessionRecord session) {
    final DateTime end = session.completedAt ??
        session.startedAt?.add(Duration(minutes: session.durationMinutes)) ??
        DateTime.now();
    final DateTime start =
        session.startedAt ?? end.subtract(Duration(minutes: session.durationMinutes));
    final String name = session.activityName.trim();

    return HourLogEntry(
      id: 'focus_${session.id}',
      label: name.isEmpty ? 'Focus' : name,
      source: HourLogSource.focus,
      activityId: session.activityId,
      startTime: start,
      endTime: end,
    );
  }

  void selectSource(String source) {
    if (_selectedSource == source) return;
    _selectedSource = source;
    _rebuildLists();
    _safeNotify();
  }

  void _rebuild() {
    final combined = <HourLogEntry>[..._storedLogs, ..._focusEntries]
      ..sort((a, b) {
        final byEnd = b.endTime.compareTo(a.endTime);
        return byEnd != 0 ? byEnd : b.startTime.compareTo(a.startTime);
      });
    _logs = combined;

    _rebuildLists();
    _rebuildToday();
    _rebuildRecentLabels();
    _safeNotify();
  }

  void _rebuildLists() {
    _filteredLogs = _selectedSource == 'all'
        ? List<HourLogEntry>.unmodifiable(_logs)
        : List<HourLogEntry>.unmodifiable(
            _logs.where((e) => e.source == _selectedSource),
          );

    final now = DateTime.now();
    final DateTime todayStart = DateTime(now.year, now.month, now.day);
    final DateTime tomorrow = todayStart.add(const Duration(days: 1));

    final today = <HourLogEntry>[];
    final recent = <HourLogEntry>[];
    for (final entry in _filteredLogs) {
      final overlapsToday =
          entry.endTime.isAfter(todayStart) && entry.startTime.isBefore(tomorrow);
      if (overlapsToday) {
        today.add(entry);
      } else if (recent.length < 30) {
        recent.add(entry);
      }
    }
    _todayLogs = List<HourLogEntry>.unmodifiable(today);
    _recentLogs = List<HourLogEntry>.unmodifiable(recent);
  }

  void _rebuildToday() {
    final now = DateTime.now();
    final DateTime todayStart = DateTime(now.year, now.month, now.day);
    final DateTime tomorrow = todayStart.add(const Duration(days: 1));

    int total = 0;
    final Map<String, int> byLabel = {};
    final Map<String, int> bySource = {};
    final Map<String, int> byPill = {};

    for (final entry in _logs) {
      final DateTime segmentStart =
          entry.startTime.isBefore(todayStart) ? todayStart : entry.startTime;
      final DateTime segmentEnd =
          entry.endTime.isAfter(tomorrow) ? tomorrow : entry.endTime;
      final int minutes = segmentEnd.difference(segmentStart).inMinutes;
      if (minutes <= 0) continue;

      total += minutes;
      byLabel[entry.label] = (byLabel[entry.label] ?? 0) + minutes;
      bySource[entry.source] = (bySource[entry.source] ?? 0) + minutes;
      final String pill = _pillLabel(entry);
      byPill[pill] = (byPill[pill] ?? 0) + minutes;
    }

    _todayTotalMinutes = total;
    _todayMinutesByLabel = Map<String, int>.unmodifiable(byLabel);
    _todayMinutesBySource = Map<String, int>.unmodifiable(bySource);
    _todayMinutesByPill = Map<String, int>.unmodifiable(byPill);
  }

  static String _pillLabel(HourLogEntry entry) {
    if (entry.source == HourLogSource.focus) return 'Focus';
    if (entry.source == HourLogSource.appUsage) {
      final app = entry.appName?.trim();
      if (app != null && app.isNotEmpty) return app;
    }
    return entry.label;
  }

  void _rebuildRecentLabels() {
    final seen = <String>{};
    final result = <String>[];
    for (final entry in _logs) {
      for (final candidate in [entry.label, entry.appName]) {
        final value = candidate?.trim();
        if (value == null || value.isEmpty) continue;
        if (seen.add(value)) result.add(value);
        if (result.length >= 10) break;
      }
      if (result.length >= 10) break;
    }
    for (final fallback in defaultLabels) {
      if (result.length >= 12) break;
      if (seen.add(fallback)) result.add(fallback);
    }
    _recentLabels = List<String>.unmodifiable(result);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _logsSub?.cancel();
    _focusSub?.cancel();
    super.dispose();
  }
}
