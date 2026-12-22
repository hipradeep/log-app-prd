import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'calendar_scheduler_controller.dart';
import '../models/activity.dart';
import '../models/check_in.dart';
import '../models/day_plan_item.dart';
import '../models/task.dart';
import '../services/activity_service.dart';
import '../services/check_in_service.dart';
import '../services/day_plan_service.dart';
import '../services/home_widget_service.dart';
import '../services/service_locator.dart';

class DashboardController extends ChangeNotifier {
  static final DateFormat _widgetTimeFormat = DateFormat('h:mm a');
  final ActivityService _activityService;
  final CheckInService _checkInService;
  final DayPlanService _dayPlanService = DayPlanService();

  StreamSubscription<List<Activity>>? _activitiesSub;
  StreamSubscription<List<CheckIn>>? _checkInsSub;
  StreamSubscription<List<Task>>? _tasksSub;
  StreamSubscription<List<DayPlanItem>>? _dayPlanSub;

  List<Activity> _activeActivities = [];
  List<CheckIn> _checkIns = [];
  List<Task> _tasks = [];
  List<DayPlanItem> _dayPlanItems = [];

  bool _isLoading = true;
  bool _activitiesLoaded = false;
  bool _checkInsLoaded = false;
  bool _tasksLoaded = false;
  String? _errorMessage;

  // Cached classified lists
  List<Activity> _pendingActivities = [];
  List<Activity> _completedActivities = [];
  List<Activity> _skippedActivities = [];
  List<CheckIn> _todayCheckIns = [];
  List<DayPlanItem> _pendingCustomTasks = [];
  List<DayPlanItem> _completedCustomTasks = [];
  Map<String, DayPlanPriority> _activityPriorityMap = {};

  // Getters
  List<Activity> get activeActivities => _activeActivities;
  List<CheckIn> get checkIns => _checkIns;
  List<Task> get tasks => _tasks;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  List<Activity> get pendingActivities => _pendingActivities;
  List<Activity> get completedActivities => _completedActivities;
  List<Activity> get skippedActivities => _skippedActivities;
  List<CheckIn> get todayCheckIns => _todayCheckIns;
  List<Activity> get todayActivities => [..._pendingActivities, ..._completedActivities, ..._skippedActivities];
  List<DayPlanItem> get pendingCustomTasks => _pendingCustomTasks;
  List<DayPlanItem> get completedCustomTasks => _completedCustomTasks;
  Map<String, DayPlanPriority> get activityPriorityMap => _activityPriorityMap;

  DashboardController({
    ActivityService? activityService,
    CheckInService? checkInService,
  }) : _activityService = activityService ?? getIt<ActivityService>(),
       _checkInService = checkInService ?? getIt<CheckInService>() {
    _deactivateAndInit();
  }

  void _deactivateAndInit() {
    _initStreams();
    _activityService.deactivateFinishedActivities().catchError((e) {
      debugPrint("Error deactivating finished activities in DashboardController: $e");
    });
    _activityService.resumeDuePausedActivities().catchError((e) {
      debugPrint("Error resuming paused activities in DashboardController: $e");
    });
  }

  void _handleStreamError(Object error) {
    _isLoading = false;
    _errorMessage = error.toString();
    notifyListeners();
  }

  void _initStreams() {
    _activitiesSub = _activityService.getActiveActivitiesStream().listen(
      (activities) {
        _activeActivities = activities;
        _activitiesLoaded = true;
        _recomputeAndNotify();
      },
      onError: _handleStreamError,
    );

    _checkInsSub = _checkInService.getCheckInsStreamForCurrentWeek().listen(
      (checkIns) {
        _checkIns = checkIns;
        _checkInsLoaded = true;
        _recomputeAndNotify();
      },
      onError: _handleStreamError,
    );

    _tasksSub = _activityService.getTasksStreamForCurrentWeek().listen(
      (tasks) {
        _tasks = tasks;
        _tasksLoaded = true;
        _recomputeAndNotify();
      },
      onError: _handleStreamError,
    );

    _dayPlanSub = _dayPlanService.getItemsForDateStream(DateTime.now()).listen(
      (items) {
        _dayPlanItems = items;
        _recomputeDayPlanCache();
        notifyListeners();
      },
      onError: (e) => debugPrint('DayPlan stream error: $e'),
    );
  }

  void _recomputeDayPlanCache() {
    final pending = <DayPlanItem>[];
    final completed = <DayPlanItem>[];
    final priorities = <String, DayPlanPriority>{};

    for (final item in _dayPlanItems) {
      if (item.activityId != null) {
        priorities[item.activityId!] = item.priority;
      } else if (item.isCompleted) {
        completed.add(item);
      } else {
        pending.add(item);
      }
    }
    _pendingCustomTasks = pending;
    _completedCustomTasks = completed;
    _activityPriorityMap = priorities;
  }

  Future<void> toggleCustomTask(DayPlanItem item) async {
    await _dayPlanService.toggleCompleted(item.id, !item.isCompleted);
  }

  bool _isToday(DateTime date, DateTime today) {
    return date.day == today.day && date.month == today.month && date.year == today.year;
  }

  void _recomputeAndNotify() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    _todayCheckIns = _checkIns.where((c) => _isToday(c.timestamp, today) && c.checked).toList();

    final List<Activity> pending = [];
    final List<Activity> completed = [];
    final List<Activity> skipped = [];

    for (var activity in _activeActivities) {
      if (!activity.repeatDays.contains(today.weekday)) {
        continue;
      }
      if (activity.startDate != null) {
        final start = DateTime(
          activity.startDate!.year,
          activity.startDate!.month,
          activity.startDate!.day,
        );
        if (today.isBefore(start)) continue;
      }
      if (activity.endDate != null) {
        final end = DateTime(
          activity.endDate!.year,
          activity.endDate!.month,
          activity.endDate!.day,
        );
        if (today.isAfter(end)) continue;
      }

      final bool isSkipped = _checkIns.any((c) =>
          _isToday(c.timestamp, today) &&
          c.activityId == activity.id &&
          c.skipped == true);

      if (isSkipped) {
        skipped.add(activity);
        continue;
      }

      final int todayCount;
      if (activity.trackingType == 'multiple') {
        final todayTask = _tasks.firstWhere(
          (s) => s.activityId == activity.id && _isToday(s.timestamp, today) && s.subTasks.isNotEmpty,
          orElse: () => Task(id: '', activityId: '', taskName: '', timestamp: today, checked: false),
        );
        todayCount = todayTask.subTasks.where((st) => st.checked).length;
      } else {
        todayCount = _todayCheckIns.where((c) => c.activityId == activity.id).length;
      }
      final bool isCompleted = todayCount >= activity.targetCount;

      if (isCompleted) {
        completed.add(activity);
      } else {
        pending.add(activity);
      }
    }

    String? getSortingTime(Activity activity) {
      if (activity.trackingType == 'multiple') {
        final todayTask = _tasks.firstWhere(
          (s) => s.activityId == activity.id && _isToday(s.timestamp, today) && s.subTasks.isNotEmpty,
          orElse: () => Task(id: '', activityId: '', taskName: '', timestamp: today, checked: false),
        );
        for (var template in activity.subTaskTemplates) {
          final parts = template.split('|');
          if (parts.length > 1) {
            final timeStr = parts.last;
            final isCheckedIn = todayTask.subTasks.any((st) => st.title == parts.first && st.checked);
            if (!isCheckedIn) {
              return timeStr;
            }
          }
        }
        for (var template in activity.subTaskTemplates) {
          final parts = template.split('|');
          if (parts.length > 1) {
            return parts.last;
          }
        }
      }
      return activity.scheduledTime;
    }

    int compareActivities(Activity a, Activity b) {
      final aTime = getSortingTime(a);
      final bTime = getSortingTime(b);
      if (aTime != null && bTime != null) {
        return aTime.compareTo(bTime);
      }
      if (aTime != null && bTime == null) {
        return -1;
      }
      if (aTime == null && bTime != null) {
        return 1;
      }
      return a.timestamp.compareTo(b.timestamp);
    }

    pending.sort(compareActivities);
    completed.sort(compareActivities);
    skipped.sort(compareActivities);

    _pendingActivities = pending;
    _completedActivities = completed;
    _skippedActivities = skipped;
    
    if (_activitiesLoaded && _checkInsLoaded && _tasksLoaded) {
      _isLoading = false;
      _syncHomeWidget(pending, now, getSortingTime);
    }
    _errorMessage = null;
    notifyListeners();
  }

  void _syncHomeWidget(
    List<Activity> pending,
    DateTime now,
    String? Function(Activity) getSortingTime,
  ) {
    final List<Activity> dueNow = [];
    final List<({Activity activity, DateTime start})> upcoming = [];

    for (final activity in pending) {
      final timeStr = getSortingTime(activity)?.trim();
      if (timeStr == null || timeStr.isEmpty || timeStr.toLowerCase() == 'null') {
        dueNow.add(activity);
        continue;
      }
      final parsed = TimeParser.parseTimeRange(timeStr);
      final startAt = DateTime(
        now.year,
        now.month,
        now.day,
        parsed.start.hour,
        parsed.start.minute,
      );
      if (!now.isBefore(startAt)) {
        dueNow.add(activity);
      } else {
        upcoming.add((activity: activity, start: startAt));
      }
    }

    upcoming.sort((a, b) => a.start.compareTo(b.start));

    final topDue = dueNow.isNotEmpty ? dueNow.first : null;
    final nextUp = upcoming.isNotEmpty ? upcoming.first : null;

    String activityTimeLabel = '';
    if (topDue != null) {
      final timeStr = getSortingTime(topDue)?.trim();
      if (timeStr != null && timeStr.isNotEmpty && timeStr.toLowerCase() != 'null') {
        final parsed = TimeParser.parseTimeRange(timeStr);
        final startAt = DateTime(now.year, now.month, now.day, parsed.start.hour, parsed.start.minute);
        activityTimeLabel = _widgetTimeFormat.format(startAt);
      }
    }

    HomeWidgetService.updatePendingActivity(
      id: topDue?.id ?? '',
      name: topDue?.name ?? '',
      symbol: topDue?.symbolValue ?? '',
      activityTimeLabel: activityTimeLabel,
      pendingCount: dueNow.length,
      nextId: nextUp?.activity.id ?? '',
      nextName: nextUp?.activity.name ?? '',
      nextSymbol: nextUp?.activity.symbolValue ?? '',
      nextTimeLabel: nextUp != null ? _widgetTimeFormat.format(nextUp.start) : '',
      nextDueAtMs: nextUp != null ? nextUp.start.millisecondsSinceEpoch : 0,
      upcomingCount: upcoming.length,
    );
  }

  Future<void> logWater() async {
    final activities = await _activityService.getAllActivities();
    Activity? waterActivity;
    for (var activity in activities) {
      final nameLower = activity.name.toLowerCase();
      if (nameLower == 'water' ||
          nameLower == 'drink water' ||
          nameLower == 'hydration' ||
          nameLower.contains('water') ||
          nameLower.contains('hydration')) {
        waterActivity = activity;
        break;
      }
    }

    String waterActivityId;
    if (waterActivity != null) {
      waterActivityId = waterActivity.id;
      if (!waterActivity.isActive) {
        await _activityService.toggleActivity(waterActivity.id, true);
      }
    } else {
      waterActivityId = await _activityService.createActivity(
        'Water',
        trackingType: 'single',
        targetCount: 8,
        description: 'Track daily water intake',
        category: 'Health',
        symbolType: 'emoji',
        symbolValue: '💧',
      );
    }

    await _checkInService.createCheckIn(
      waterActivityId,
      DateTime.now(),
      true,
    );
  }

  @override
  void dispose() {
    _activitiesSub?.cancel();
    _checkInsSub?.cancel();
    _tasksSub?.cancel();
    _dayPlanSub?.cancel();
    super.dispose();
  }
}
