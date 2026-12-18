import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../models/activity.dart';
import '../models/check_in.dart';
import '../models/day_plan_item.dart';
import '../models/task.dart';
import '../services/activity_service.dart';
import '../services/check_in_service.dart';
import '../services/day_plan_service.dart';
import '../services/service_locator.dart';

class DayPlannerController extends ChangeNotifier {
  final ActivityService _activityService;
  final CheckInService _checkInService;
  final DayPlanService _dayPlanService;
  final DateTime today;

  StreamSubscription<List<Activity>>? _activitiesSub;
  StreamSubscription<List<CheckIn>>? _checkInsSub;
  StreamSubscription<List<Task>>? _tasksSub;
  StreamSubscription<List<DayPlanItem>>? _planItemsSub;
  StreamSubscription<List<DayPlanItem>>? _dueItemsSub;

  List<Activity> _allActivities = const [];
  List<CheckIn> _checkIns = const [];
  List<Task> _tasks = const [];
  List<DayPlanItem> _planItems = const [];
  List<DayPlanItem> _dueItems = const [];

  // Cached view lists (computed once per stream update, never in build)
  List<Activity> _todayActivities = const [];
  Set<String> _placedActivityIds = const {};
  Set<String> _completedActivityIds = const {};
  List<DayPlanItem> _highItems = const [];
  List<DayPlanItem> _mediumItems = const [];
  List<DayPlanItem> _lowItems = const [];
  DayPlanPriority _selectedPriority = DayPlanPriority.high;

  DayPlannerController({
    ActivityService? activityService,
    CheckInService? checkInService,
    DayPlanService? dayPlanService,
    DateTime? date,
  })  : _activityService = activityService ?? getIt<ActivityService>(),
        _checkInService = checkInService ?? getIt<CheckInService>(),
        _dayPlanService = dayPlanService ?? DayPlanService(),
        today = _normalizeDate(date ?? DateTime.now()) {
    _initStreams();
  }

  static DateTime _normalizeDate(DateTime d) => DateTime(d.year, d.month, d.day);

  List<Activity> get todayActivities => _todayActivities;
  Set<String> get placedActivityIds => _placedActivityIds;
  Set<String> get completedActivityIds => _completedActivityIds;
  List<DayPlanItem> get dueItems => _dueItems;
  List<DayPlanItem> get highItems => _highItems;
  List<DayPlanItem> get mediumItems => _mediumItems;
  List<DayPlanItem> get lowItems => _lowItems;
  DayPlanPriority get selectedPriority => _selectedPriority;

  void selectPriority(DayPlanPriority priority) {
    if (_selectedPriority == priority) return;
    _selectedPriority = priority;
    notifyListeners();
  }

  void _initStreams() {
    _activitiesSub = _activityService.getActivitiesStream().listen((activities) {
      _allActivities = activities;
      _recomputeActivities();
      _recomputeCompletedActivities();
      notifyListeners();
    });

    _checkInsSub = _checkInService.getCheckInsStreamForCurrentWeek().listen((checkIns) {
      _checkIns = checkIns;
      _recomputeCompletedActivities();
      notifyListeners();
    });

    _tasksSub = _activityService.getTasksStreamForCurrentWeek().listen((tasks) {
      _tasks = tasks;
      _recomputeCompletedActivities();
      notifyListeners();
    });

    _planItemsSub = _dayPlanService.getItemsForDateStream(today).listen((items) {
      _planItems = items;
      _recomputePlanBuckets();
      notifyListeners();
    });

    _dueItemsSub = _dayPlanService.getDueCustomItemsStream(today).listen((items) {
      _dueItems = items;
      notifyListeners();
    });
  }

  bool _isScheduledForToday(Activity a) {
    if (!a.isActive) return false;
    if (a.startDate != null) {
      final start = _normalizeDate(a.startDate!);
      if (today.isBefore(start)) return false;
    }
    if (a.endDate != null) {
      final end = _normalizeDate(a.endDate!);
      if (today.isAfter(end)) return false;
    }
    if (a.repeatDays.isEmpty) return true;
    return a.repeatDays.contains(today.weekday);
  }

  void _recomputeActivities() {
    _todayActivities = _allActivities.where(_isScheduledForToday).toList();
  }

  void _recomputeCompletedActivities() {
    final Map<String, int> checkInCounts = {};
    for (final c in _checkIns) {
      if (c.checked &&
          !c.skipped &&
          c.timestamp.year == today.year &&
          c.timestamp.month == today.month &&
          c.timestamp.day == today.day) {
        checkInCounts[c.activityId] = (checkInCounts[c.activityId] ?? 0) + 1;
      }
    }

    final Map<String, int> taskCounts = {};
    for (final t in _tasks) {
      if (t.subTasks.isNotEmpty &&
          t.timestamp.year == today.year &&
          t.timestamp.month == today.month &&
          t.timestamp.day == today.day &&
          !taskCounts.containsKey(t.activityId)) {
        taskCounts[t.activityId] = t.subTasks.where((st) => st.checked).length;
      }
    }

    final completed = <String>{};
    for (final a in _todayActivities) {
      final target = a.targetCount > 0 ? a.targetCount : 1;
      final count = math.max(
        taskCounts[a.id] ?? 0,
        checkInCounts[a.id] ?? 0,
      );
      if (count >= target) {
        completed.add(a.id);
      }
    }
    _completedActivityIds = completed;
  }

  void _recomputePlanBuckets() {
    final placed = <String>{};
    final high = <DayPlanItem>[];
    final medium = <DayPlanItem>[];
    final low = <DayPlanItem>[];

    for (final item in _planItems) {
      if (item.activityId != null) {
        placed.add(item.activityId!);
      }
      switch (item.priority) {
        case DayPlanPriority.high:
          high.add(item);
          break;
        case DayPlanPriority.medium:
          medium.add(item);
          break;
        case DayPlanPriority.low:
          low.add(item);
          break;
      }
    }

    _placedActivityIds = placed;
    _highItems = high;
    _mediumItems = medium;
    _lowItems = low;
  }

  Future<void> addNewTask(String title) async {
    await _dayPlanService.addItem(
      title: title,
      priority: _selectedPriority,
      date: today,
    );
  }

  Future<void> handleDrop(Object data, DayPlanPriority targetPriority) async {
    if (data is Activity) {
      await _dayPlanService.addItem(
        title: data.name,
        priority: targetPriority,
        date: today,
        activityId: data.id,
        symbolValue: data.symbolValue,
      );
    } else if (data is DayPlanItem) {
      final todayKey = DayPlanService.formatDateKey(today);
      if (data.dateKey != todayKey || data.priority != targetPriority) {
        await _dayPlanService.reprioritizeItem(data.id, targetPriority, today);
      }
    }
  }

  Future<void> deleteItem(String id) => _dayPlanService.deleteItem(id);

  @override
  void dispose() {
    _activitiesSub?.cancel();
    _checkInsSub?.cancel();
    _tasksSub?.cancel();
    _planItemsSub?.cancel();
    _dueItemsSub?.cancel();
    super.dispose();
  }
}
