import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/fasting_entry.dart';
import '../services/fasting_service.dart';
import '../services/service_locator.dart';

class FastingController extends ChangeNotifier {
  final FastingService _fastingService = getIt<FastingService>();

  StreamSubscription<List<FastingEntry>>? _logsSub;
  StreamSubscription<FastingSettings>? _settingsSub;
  Timer? _ticker;

  List<FastingEntry> _logs = [];
  FastingSettings _settings = const FastingSettings();
  DateTime? _pendingStartTime;
  bool _isLoadingLogs = true;
  bool _isLoadingSettings = true;
  String? _errorMessage;
  bool _isDisposed = false;

  List<FastingEntry> get logs => _logs;
  FastingSettings get settings => _settings;
  DateTime? get pendingStartTime => _pendingStartTime;
  bool get isLoading => _isLoadingLogs || _isLoadingSettings;
  String? get errorMessage => _errorMessage;

  FastingEntry? get activeFast {
    for (final entry in _logs) {
      if (entry.isActive) return entry;
    }
    return null;
  }

  int get targetHours => activeFast?.goalHours ?? _settings.goalHours;

  double get progress {
    final active = activeFast;
    if (active == null || targetHours <= 0) return 0.0;
    return (active.durationHours / targetHours).clamp(0.0, 1.0);
  }

  FastingController() {
    _initStreams();
  }

  void _safeNotify() {
    if (!_isDisposed) notifyListeners();
  }

  void _initStreams() {
    _logsSub = _fastingService.getFastingLogsStream().listen(
      (data) {
        _logs = data;
        _isLoadingLogs = false;
        _errorMessage = null;
        _syncTicker();
        _safeNotify();
      },
      onError: (Object error) {
        _isLoadingLogs = false;
        _errorMessage = error.toString();
        _safeNotify();
      },
    );

    _settingsSub = _fastingService.getFastingSettingsStream().listen(
      (data) {
        _settings = data;
        _isLoadingSettings = false;
        _errorMessage = null;
        _safeNotify();
      },
      onError: (Object error) {
        _isLoadingSettings = false;
        _errorMessage = error.toString();
        _safeNotify();
      },
    );
  }

  void _syncTicker() {
    if (activeFast != null) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        _safeNotify();
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void setPendingStartTime(DateTime startTime) {
    _pendingStartTime = startTime;
    _safeNotify();
  }

  Future<void> startFast({DateTime? startTime}) async {
    if (activeFast != null) return;
    final effectiveStart = startTime ?? _pendingStartTime ?? DateTime.now();
    _pendingStartTime = null;
    await _fastingService.startFast(_settings.goalHours, startTime: effectiveStart);
  }

  Future<void> endActiveFast() async {
    final active = activeFast;
    if (active == null) return;
    _pendingStartTime = null;
    await _fastingService.endFast(active.id);
  }

  Future<void> updateStartTime(DateTime startTime) async {
    final active = activeFast;
    if (active == null) return;
    await _fastingService.updateStartTime(active.id, startTime);
  }

  Future<void> updateGoalHours(int hours) async {
    if (hours <= 0) return;
    await _fastingService.updateGoalHours(hours);
    final active = activeFast;
    if (active != null) {
      await _fastingService.updateActiveGoalHours(active.id, hours);
    }
  }

  Future<void> deleteFast(String id) async {
    await _fastingService.deleteFast(id);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _ticker?.cancel();
    _logsSub?.cancel();
    _settingsSub?.cancel();
    super.dispose();
  }
}
