import 'package:flutter/material.dart';
import 'dart:math';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/app_spacers.dart';
import '../widgets/glow_blob.dart';
import '../widgets/full_screen_page.dart';
import '../widgets/activity_check_in_sheet.dart';
import '../widgets/party_celebration_overlay.dart';
import '../widgets/app_toast.dart';
import '../widgets/activity_chip.dart';

import '../models/activity.dart';
import '../models/day_plan_item.dart';
import '../services/note_service.dart';
import '../services/check_in_service.dart';
import '../services/service_locator.dart';
import 'note_write_screen.dart';
import 'calendar_scheduler_screen.dart';
import '../controllers/dashboard_controller.dart';
import '../widgets/app_provider.dart';
import 'pomodoro_activities_screen.dart';
import 'pomodoro_timer_screen.dart';
import '../services/cache_service.dart';
import '../widgets/dashboard_quick_actions.dart';
import '../widgets/add_transaction_sheet.dart';
import '../widgets/water_log_sheet.dart';

import '../widgets/app_empty_state.dart';
import 'track_activities_screen.dart';
import '../widgets/dashboard_summary_card.dart';

class DashboardScreen extends StatefulWidget {
  final CheckInService checkInService;
  final NoteService noteService;

  DashboardScreen({
    super.key,
    CheckInService? checkInService,
    NoteService? noteService,
  })  : checkInService = checkInService ?? getIt<CheckInService>(),
        noteService = noteService ?? getIt<NoteService>();

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final CheckInService _checkInService;
  late final NoteService _noteService;
  
  final ValueNotifier<Set<String>> _selectedActivityIds = ValueNotifier({});
  late final DashboardController _controller;
  static final DateFormat _dateFormat = DateFormat('EEEE, MMM d');





  @override
  void initState() {
    super.initState();
    _checkInService = widget.checkInService;
    _noteService = widget.noteService;
    _controller = DashboardController(
      checkInService: widget.checkInService,
    );
  }

  @override
  void dispose() {
    _selectedActivityIds.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppProvider<DashboardController>(
      notifier: _controller,
      child: Builder(
        builder: (context) {
          final controller = AppProvider.watch<DashboardController>(context);
          return FullScreenPage(
            showScaffold: false,
            isScrollable: true,
            title: 'LOG',
            headerSpacing: 88.0,
            padding: EdgeInsets.zero,
            actions: [
              GestureDetector(
                onTap: _navigateToCalendar,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppTheme.borderColor(context),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.calendar_today_rounded,
                    color: AppTheme.textPrimaryColor(context),
                    size: 20,
                  ),
                ),
              ),
            ],
            backgroundWidgets: _buildBackgroundWidgets(context),
            children: _buildBodyChildren(context, controller),
          );
        },
      ),
    );
  }

  List<Widget> _buildBodyChildren(BuildContext context, DashboardController controller) {
    if (controller.errorMessage != null) {
      return [
        SizedBox(
          height: MediaQuery.sizeOf(context).height - 200,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Failed to load dashboard:\n${controller.errorMessage}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.errorColor),
              ),
            ),
          ),
        ),
      ];
    }
    if (controller.isLoading) {
      return [
        SizedBox(
          height: MediaQuery.sizeOf(context).height - 200,
          child: Center(
            child: CircularProgressIndicator(color: AppTheme.primaryColor),
          ),
        ),
      ];
    }
    return [
      _buildHeaderDate(context),
      const VGapMd(),
      RepaintBoundary(
        child: DashboardSummaryCard(
          activities: controller.todayActivities,
          checkIns: controller.checkIns,
          subTasks: controller.tasks,
        ),
      ),
      const VGapSm(),
      DashboardQuickActions(
        onFocus: _handleFocusAction,
        onWater: _handleWaterAction,
        onNewJournal: _handleNewJournalAction,
        onAddTransaction: _handleAddTransactionAction,
      ),
      const VGapSm(),
      _buildActivitiesAndCalendarSection(context, controller),
      const VGapXxl(),
      const VGapXxl(),
      const VGapXxl(),
    ];
  }

  List<Widget> _buildBackgroundWidgets(BuildContext context) {
    return [
      GlowBlob(
        top: -50,
        left: -50,
        size: 250,
        color: AppTheme.primaryColor,
        opacity: 0.12,
      ),
      GlowBlob(
        bottom: Responsive.heightPercent(context, 20),
        right: -60,
        size: 300,
        color: AppTheme.primaryLight,
        opacity: 0.06,
      ),
    ];
  }

  Widget _buildHeaderDate(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            _dateFormat.format(DateTime.now()).toUpperCase(),
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.primaryAccentColor(context),
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivitiesAndCalendarSection(BuildContext context, DashboardController controller) {
    if (controller.todayActivities.isEmpty &&
        controller.pendingCustomTasks.isEmpty &&
        controller.completedCustomTasks.isEmpty) {
      return AppEmptyState(
        icon: Icons.playlist_add_check_rounded,
        title: 'No Activities for Today',
        description: 'Choose activities to track, or customize your schedule in settings.',
        actionLabel: 'Track Activities',
        onActionPressed: _navigateToTrackActivities,
      );
    }

    // O(1) lookup maps for today's counts instead of O(N*M) list scans per activity
    final now = DateTime.now();
    final Map<String, int> todayTaskCountByActivity = {};
    for (final s in controller.tasks) {
      if (s.subTasks.isNotEmpty &&
          s.timestamp.day == now.day &&
          s.timestamp.month == now.month &&
          s.timestamp.year == now.year &&
          !todayTaskCountByActivity.containsKey(s.activityId)) {
        todayTaskCountByActivity[s.activityId] = s.subTasks.where((st) => st.checked).length;
      }
    }
    final Map<String, int> todayCheckInCountByActivity = {};
    for (final c in controller.todayCheckIns) {
      todayCheckInCountByActivity[c.activityId] =
          (todayCheckInCountByActivity[c.activityId] ?? 0) + 1;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildActiveActivitiesList(
          context,
          controller.pendingActivities,
          todayCheckInCountByActivity,
          todayTaskCountByActivity,
          customTasks: controller.pendingCustomTasks,
          priorityMap: controller.activityPriorityMap,
          onToggleCustomTask: controller.toggleCustomTask,
          isCompletedList: false,
        ),
        if (controller.skippedActivities.isNotEmpty) ...[
          const VGapSm(),
          _buildActiveActivitiesList(
            context,
            controller.skippedActivities,
            todayCheckInCountByActivity,
            todayTaskCountByActivity,
            priorityMap: controller.activityPriorityMap,
            isCompletedList: false,
            isSkippedList: true,
          ),
        ],
        if (controller.completedActivities.isNotEmpty ||
            controller.completedCustomTasks.isNotEmpty) ...[
          const VGapSm(),
          _buildActiveActivitiesList(
            context,
            controller.completedActivities,
            todayCheckInCountByActivity,
            todayTaskCountByActivity,
            customTasks: controller.completedCustomTasks,
            priorityMap: controller.activityPriorityMap,
            onToggleCustomTask: controller.toggleCustomTask,
            isCompletedList: true,
          ),
        ],
        const VGapSm(),
      ],
    );
  }

  static int _priorityRank(DayPlanPriority? p) {
    return switch (p) {
      DayPlanPriority.high => 0,
      DayPlanPriority.medium => 1,
      DayPlanPriority.low => 2,
      null => 3,
    };
  }

  Widget _buildActiveActivitiesList(
    BuildContext context,
    List<Activity> activities,
    Map<String, int> todayCheckInCountByActivity,
    Map<String, int> todayTaskCountByActivity, {
    List<DayPlanItem> customTasks = const [],
    Map<String, DayPlanPriority> priorityMap = const {},
    Future<void> Function(DayPlanItem item)? onToggleCustomTask,
    required bool isCompletedList,
    bool isSkippedList = false,
  }) {
    if (activities.isEmpty && customTasks.isEmpty) return const SizedBox.shrink();

    final List<({int rank, Widget chip})> entries = [
      for (final activity in activities)
        (
          rank: _priorityRank(priorityMap[activity.id]),
          chip: Builder(
            builder: (context) {
              final int count = activity.trackingType == 'multiple'
                  ? (todayTaskCountByActivity[activity.id] ?? 0)
                  : (todayCheckInCountByActivity[activity.id] ?? 0);
              return ActivityChip(
                key: ValueKey(activity.id),
                activity: activity,
                todayCount: count,
                isSkipped: isSkippedList,
                isSelected: _selectedActivityIds.value.contains(activity.id),
                priority: priorityMap[activity.id],
                onTap: () {
                  if (_selectedActivityIds.value.isNotEmpty && !isCompletedList) {
                    final newSet = Set<String>.from(_selectedActivityIds.value);
                    if (newSet.contains(activity.id)) {
                      newSet.remove(activity.id);
                    } else {
                      newSet.add(activity.id);
                    }
                    _selectedActivityIds.value = newSet;
                    return;
                  }
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (context) => ActivityCheckInSheet(
                      activity: activity,
                    ),
                  );
                },
                onLongPress: isCompletedList
                    ? null
                    : () {
                        final newSet = Set<String>.from(_selectedActivityIds.value);
                        if (newSet.contains(activity.id)) {
                          newSet.remove(activity.id);
                        } else {
                          newSet.add(activity.id);
                        }
                        _selectedActivityIds.value = newSet;
                      },
              );
            },
          ),
        ),
      for (final task in customTasks)
        (
          rank: _priorityRank(task.priority),
          chip: _CustomTaskChip(
            key: ValueKey('custom_${task.id}'),
            item: task,
            onTap: () {
              if (!task.isCompleted) {
                PartyCelebrationOverlay.show(context);
              }
              onToggleCustomTask?.call(task);
            },
          ),
        ),
    ]..sort((a, b) => a.rank.compareTo(b.rank));

    return ValueListenableBuilder<Set<String>>(
      valueListenable: _selectedActivityIds,
      builder: (context, selectedIds, child) {
        final hasSelection = activities.any((activity) => selectedIds.contains(activity.id));

        return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isSkippedList
            ? AppTheme.warningColor.withValues(alpha: 0.04)
            : (isCompletedList 
                ? AppTheme.successColor.withValues(alpha: 0.04)
                : AppTheme.surface(context).withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
        border: Border.all(
          color: isSkippedList
              ? AppTheme.warningColor.withValues(alpha: 0.15)
              : (isCompletedList
                  ? AppTheme.successColor.withValues(alpha: 0.15)
                  : AppTheme.borderColor(context)),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 28,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(
                      isSkippedList
                          ? Icons.next_plan_rounded
                          : (isCompletedList ? Icons.check_circle_rounded : Icons.star_rounded), 
                      color: isSkippedList
                          ? AppTheme.warningColor
                          : (isCompletedList ? AppTheme.successColor : Colors.amber), 
                      size: 16,
                    ),
                    const HGapSm(),
                    Text(
                      (isSkippedList
                          ? 'Skipped Today'
                          : (isCompletedList ? 'Completed Today' : 'Active Activities')).toUpperCase(),
                      style: AppTheme.bodySmall.copyWith(
                        color: isSkippedList
                            ? AppTheme.warningColor
                            : (isCompletedList
                                ? AppTheme.successColor
                                : AppTheme.textPrimaryColor(context)),
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
                if (!isCompletedList && !isSkippedList && hasSelection)
                GestureDetector(
                  onTap: () => _handleSkipSelected(context, activities),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.warningColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppTheme.warningColor.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.double_arrow_rounded, 
                          color: AppTheme.warningColor, 
                          size: 12,
                        ),
                        const HGapXs(),
                        Text(
                          'Skip',
                          style: AppTheme.bodySmall.copyWith(
                            color: AppTheme.warningColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (isSkippedList && hasSelection)
                GestureDetector(
                  onTap: () => _handleActivateSelected(context, activities),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.successColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppTheme.successColor.withValues(alpha: 0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.undo_rounded, 
                          color: AppTheme.successColor, 
                          size: 12,
                        ),
                        const HGapXs(),
                        Text(
                          'Activate',
                          style: AppTheme.bodySmall.copyWith(
                            color: AppTheme.successColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const VGapSm(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: entries.map((e) => e.chip).toList(),
          ),
        ],
      ),
    );
    });
  }





  void _handleSkipSelected(BuildContext context, List<Activity> sectionActivities) {
    final selectedIds = _selectedActivityIds.value;
    final selected = sectionActivities.where((a) => selectedIds.contains(a.id)).toList();
    final toSkip = selected.where((a) => a.skippable).toList();
    final nonSkippable = selected.where((a) => !a.skippable).toList();

    if (nonSkippable.isNotEmpty && toSkip.isEmpty) {
      AppToast.show(
        context: context,
        message: nonSkippable.length == 1
            ? '"${nonSkippable.first.name}" is not skippable'
            : '${nonSkippable.length} activities are not skippable',
        backgroundColor: AppTheme.warningColor,
      );
      _selectedActivityIds.value = {};
      return;
    }

    for (var activity in toSkip) {
      _executeSkipActivity(context, activity);
    }
    _selectedActivityIds.value = {};
  }

  void _handleActivateSelected(BuildContext context, List<Activity> activities) {
    final selectedIds = _selectedActivityIds.value;
    final toActivate = activities.where((activity) => selectedIds.contains(activity.id)).toList();
    if (toActivate.isEmpty) return;
    for (var activity in toActivate) {
      _executeActivateActivity(context, activity);
    }
    _selectedActivityIds.value = {};
  }

  void _executeActivateActivity(BuildContext context, Activity activity) async {
    try {
      AppToast.show(
        context: context,
        message: '"${activity.name}" activated',
        backgroundColor: AppTheme.successColor,
      );
      await _checkInService.deleteSkippedCheckInForToday(activity.id);
    } catch (e) {
      if (!context.mounted) return;
      AppToast.show(
        context: context,
        message: 'Failed to activate: $e',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  void _executeSkipActivity(BuildContext context, Activity activity) async {
    try {
      AppToast.show(
        context: context,
        message: '"${activity.name}" marked as skipped',
        backgroundColor: AppTheme.warningColor,
        actionLabel: 'UNDO',
        onActionPressed: () async {
          try {
            AppToast.show(
              context: context,
              message: 'Skip undone successfully',
              backgroundColor: AppTheme.successColor,
            );
            await _checkInService.deleteSkippedCheckInForToday(activity.id);
          } catch (e) {
            if (!context.mounted) return;
            AppToast.show(
              context: context,
              message: 'Failed to undo: $e',
              backgroundColor: AppTheme.errorColor,
            );
          }
        },
      );
      await _checkInService.createCheckIn(activity.id, DateTime.now(), false, skipped: true);
    } catch (e) {
      if (!context.mounted) return;
      AppToast.show(
        context: context,
        message: 'Failed to skip: $e',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }





  // QUICK ACTIONS NAMED HANDLERS
  void _handleFocusAction() async {
    final activeSession = await CacheService().getActivePomodoroSession();
    if (activeSession != null) {
      final endTimestamp = activeSession['endTimestamp'] as int? ?? 0;
      final isRunning = activeSession['isRunning'] as bool? ?? false;
      final now = DateTime.now().millisecondsSinceEpoch;
      
      final isPaused = !isRunning;
      final savedSeconds = activeSession['secondsRemaining'] as int? ?? 0;
      
      if ((isRunning && now < endTimestamp) || (isPaused && savedSeconds > 0)) {
        final activityJson = activeSession['activity'] as Map<String, dynamic>;
        final remainingQueueJson = activeSession['remainingQueue'] as List<dynamic>? ?? [];
        final initialDurationMinutes = activeSession['initialDurationMinutes'] as int?;
        
        final activity = Activity.fromJson(activityJson);
        final remainingQueue = remainingQueueJson
            .map((a) => Activity.fromJson(Map<String, dynamic>.from(a as Map)))
            .toList();
            
        final secondsRemaining = isRunning 
            ? ((endTimestamp - now) / 1000).round()
            : savedSeconds;
            
        if (mounted) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PomodoroTimerScreen(
                activity: activity,
                remainingQueue: remainingQueue,
                initialDurationMinutes: initialDurationMinutes,
                initialSecondsRemaining: secondsRemaining,
                initialIsRunning: isRunning,
              ),
            ),
          );
          return;
        }
      }
    }

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const PomodoroActivitiesScreen(),
        ),
      );
    }
  }


  void _handleWaterAction() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const WaterLogSheet(),
    );
  }

  void _handleNewJournalAction() async {
    int dayNum = 1;
    try {
      dayNum = await _noteService.getNextDayNumber();
    } catch (e) {
      // fallback to 1
    }

    if (!mounted) return;

    String tagName = 'Daily';
    if (_controller.activeActivities.isNotEmpty) {
      final random = Random();
      tagName = _controller.activeActivities[random.nextInt(_controller.activeActivities.length)].name;
    }
    final defaultTitle = 'Day $dayNum | "$tagName Feeling"';

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NoteWriteScreen(initialTitle: defaultTitle),
      ),
    );
  }

  void _handleAddTransactionAction() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const AddTransactionSheet(),
    );
  }

  void _navigateToCalendar() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const CalendarSchedulerScreen(),
      ),
    );
  }

  void _navigateToTrackActivities() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const TrackActivitiesScreen(),
      ),
    );
  }
}

class _CustomTaskChip extends StatelessWidget {
  final DayPlanItem item;
  final VoidCallback onTap;

  const _CustomTaskChip({
    super.key,
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color priorityColor = switch (item.priority) {
      DayPlanPriority.high => AppTheme.errorColor,
      DayPlanPriority.medium => AppTheme.warningColor,
      DayPlanPriority.low => AppTheme.primaryColor,
    };
    final isCompleted = item.isCompleted;
    final accentColor = isCompleted ? AppTheme.successColor : priorityColor;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: isCompleted ? 0.12 : 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: accentColor.withValues(alpha: isCompleted ? 0.35 : 0.25),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: isCompleted ? 1.0 : 0.0,
                    strokeWidth: 2.5,
                    backgroundColor: AppTheme.borderColor(context),
                    valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                  ),
                  if (isCompleted)
                    Icon(
                      Icons.check_rounded,
                      color: accentColor,
                      size: 12,
                    )
                  else
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: priorityColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
            const HGapSm(),
            if (item.symbolValue != null && item.symbolValue!.isNotEmpty) ...[
              Text(item.symbolValue!, style: const TextStyle(fontSize: 13)),
              const HGapXs(),
            ],
            Flexible(
              child: Text(
                item.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isCompleted
                      ? AppTheme.textSecondaryColor(context)
                      : AppTheme.textPrimaryColor(context),
                  decoration: isCompleted ? TextDecoration.lineThrough : null,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
