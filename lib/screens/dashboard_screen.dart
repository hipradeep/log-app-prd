import 'package:flutter/material.dart';
import 'dart:math';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/app_spacers.dart';
import '../widgets/glow_blob.dart';
import '../widgets/full_screen_page.dart';
import '../widgets/app_bar_icon_button.dart';
import '../widgets/activity_check_in_sheet.dart';
import '../widgets/party_celebration_overlay.dart';
import '../widgets/app_toast.dart';
import '../widgets/activity_chip.dart';
import 'manage_labels_screen.dart';

import '../models/activity.dart';
import '../models/day_plan_item.dart';
import '../services/note_service.dart';
import '../services/check_in_service.dart';
import '../services/home_widget_service.dart';
import '../services/notification_service.dart';
import '../services/water_service.dart';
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
import '../widgets/rules_secrets_sheet.dart';
import '../widgets/sticky_note_reminder_dialog.dart';
import '../models/note_entity.dart';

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

class _DashboardScreenState extends State<DashboardScreen>
    with AutomaticKeepAliveClientMixin {
  late final CheckInService _checkInService;
  late final NoteService _noteService;
  
  final ValueNotifier<Set<String>> _selectedActivityIds = ValueNotifier({});
  final Set<String> _collapsedActivityGroups = {};
  bool _useActivityV2 = true;
  late final DashboardController _controller;
  static final DateFormat _dateFormat = DateFormat('EEEE, MMM d');
  String? _pendingWidgetActivityId;
  static bool _hasShownStartupRemindersThisLaunch = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _checkInService = widget.checkInService;
    _noteService = widget.noteService;
    _controller = DashboardController(
      checkInService: widget.checkInService,
    );
    _controller.addListener(_onControllerChangedForWidget);
    HomeWidgetService.setWidgetActionHandler(_handleWidgetAction);
    _checkInitialWidgetAction();
    NotificationService.setActivityReminderTapHandler(_handleActivityReminderTap);
    _checkInitialActivityReminder();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeShowStartupReminders();
    });
  }

  Future<void> _maybeShowStartupReminders() async {
    if (_hasShownStartupRemindersThisLaunch) return;
    _hasShownStartupRemindersThisLaunch = true;

    List<NoteEntity> reminders;
    try {
      reminders = await _noteService.getUnacknowledgedReminders();
    } catch (e) {
      debugPrint('Failed to load startup reminders: $e');
      return;
    }

    if (!mounted || reminders.isEmpty) return;
    showDialog(
      context: context,
      builder: (_) => StickyNoteReminderDialog(
        reminders: reminders,
        noteService: _noteService,
      ),
    );
  }

  Future<void> _showRemindersDialogFromAppBar() async {
    List<NoteEntity> reminders;
    try {
      reminders = await _noteService.getUnacknowledgedReminders();
    } catch (e) {
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: 'Failed to load reminders: $e',
        backgroundColor: AppTheme.errorColor,
      );
      return;
    }

    if (!mounted) return;
    if (reminders.isEmpty) {
      AppToast.show(
        context: context,
        message: 'No pending reminders',
      );
      return;
    }

    showDialog(
      context: context,
      builder: (_) => StickyNoteReminderDialog(
        reminders: reminders,
        noteService: _noteService,
      ),
    );
  }

  Future<void> _checkInitialActivityReminder() async {
    final id = await NotificationService.getInitialActivityReminderId();
    if (id != null && id.isNotEmpty && mounted) {
      _handleActivityReminderTap(id);
    }
  }

  void _handleActivityReminderTap(String activityId) {
    if (!mounted || activityId.isEmpty) return;
    if (_controller.isLoading) {
      _pendingWidgetActivityId = activityId;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openCheckInForActivity(activityId);
    });
  }

  void _openCheckInForActivity(String activityId) {
    final candidates = [..._controller.todayActivities, ..._controller.activeActivities];
    final target = candidates.where((a) => a.id == activityId).firstOrNull;
    if (target == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ActivityCheckInSheet(activity: target),
    );
  }

  Future<void> _checkInitialWidgetAction() async {
    final action = await HomeWidgetService.getInitialWidgetAction();
    if (action != null && mounted) {
      _handleWidgetAction(action.action, action.activityId);
    }
  }

  void _handleWidgetAction(String action, String activityId) {
    if (!mounted) return;
    if (action == HomeWidgetService.actionOpenWater) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handleWaterAction();
      });
      return;
    }
    if (action == HomeWidgetService.actionAddWater250) {
      _logWaterFromWidget();
      return;
    }
    if (action != HomeWidgetService.actionCheckPending) return;
    if (_controller.isLoading) {
      _pendingWidgetActivityId = activityId;
      return;
    }
    // Make sure the first frame exists before showing a sheet (cold start).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openPendingActivityFromWidget(activityId);
    });
  }

  Future<void> _logWaterFromWidget() async {
    try {
      await getIt<WaterService>().addWaterLog(250.0);
      if (mounted) {
        AppToast.show(
          context: context,
          message: '+250 ml water logged',
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context: context,
          message: 'Failed to log water: $e',
          backgroundColor: AppTheme.errorColor,
        );
      }
    }
  }

  void _onControllerChangedForWidget() {
    final pendingId = _pendingWidgetActivityId;
    if (pendingId == null || _controller.isLoading || !mounted) return;
    _pendingWidgetActivityId = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _openPendingActivityFromWidget(pendingId);
      }
    });
  }

  void _openPendingActivityFromWidget(String activityId) {
    final candidates = [..._controller.todayActivities, ..._controller.activeActivities];
    final target = candidates.where((a) => a.id == activityId).firstOrNull ??
        _controller.pendingActivities.firstOrNull;
    if (target == null) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ActivityCheckInSheet(activity: target),
    );
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChangedForWidget);
    _selectedActivityIds.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AppProvider<DashboardController>(
      notifier: _controller,
      child: Builder(
        builder: (context) {
          final controller = AppProvider.watch<DashboardController>(context);
          return FullScreenPage(
            showScaffold: false,
            isScrollable: true,
            title: 'LOG',
            headerSpacing: 64.0,
            padding: EdgeInsets.zero,
            actions: [
              AppBarIconButton(
                icon: Icons.sticky_note_2_outlined,
                tooltip: 'Reminders',
                onTap: _showRemindersDialogFromAppBar,
              ),
              const HGapSm(),
              AppBarIconButton(
                icon: Icons.calendar_today_rounded,
                tooltip: 'Calendar',
                onTap: _navigateToCalendar,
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
      const VGapMd(),
      _buildHeaderDate(context),
      const VGapXs(),
      RepaintBoundary(
        child: DashboardSummaryCard(
          activities: controller.todayActivities,
          checkIns: controller.checkIns,
          subTasks: controller.tasks,
        ),
      ),
      const VGapXs(),
      DashboardQuickActions(
        onFocus: _handleFocusAction,
        onWater: _handleWaterAction,
        onNewJournal: _handleNewJournalAction,
        onAddTransaction: _handleAddTransactionAction,
        dayPlannerCompleted: controller.completedCustomTasks.length +
            controller.activityPriorityMap.keys
                .where((id) => controller.completedActivities.any((a) => a.id == id))
                .length,
        dayPlannerTotal: controller.activityPriorityMap.length +
            controller.pendingCustomTasks.length +
            controller.completedCustomTasks.length,
      ),
      const VGapXs(),
      _buildActivitiesAndCalendarSection(context, controller),
      SizedBox(height: 68 + MediaQuery.paddingOf(context).bottom + 24),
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
      padding: const EdgeInsets.symmetric(horizontal: 20),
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
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppEmptyState(
            icon: Icons.playlist_add_check_rounded,
            title: 'No Activities for Today',
            description: 'Choose activities to track, or customize your schedule in settings.',
            actionLabel: 'Track Activities',
            onActionPressed: _navigateToTrackActivities,
          ),
          _DashboardMenuCard(
            onNotesTap: _openRulesSecretsSheet,
          ),
          const VGapSm(),
        ],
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
          priorityMap: controller.activityPriorityMap,
          isCompletedList: false,
        ),
        if (controller.pendingCustomTasks.isNotEmpty ||
            controller.completedCustomTasks.isNotEmpty) ...[
          const VGapSm(),
          _buildTodosCard(context, controller),
        ],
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
        if (controller.completedActivities.isNotEmpty) ...[
          const VGapSm(),
          _buildActiveActivitiesList(
            context,
            controller.completedActivities,
            todayCheckInCountByActivity,
            todayTaskCountByActivity,
            priorityMap: controller.activityPriorityMap,
            isCompletedList: true,
          ),
        ],
        const VGapSm(),
        _DashboardMenuCard(
          onNotesTap: _openRulesSecretsSheet,
        ),
        const VGapSm(),
      ],
    );
  }

  Widget _buildTodosCard(BuildContext context, DashboardController controller) {
    final pending = controller.pendingCustomTasks;
    final completed = controller.completedCustomTasks;
    final allTodos = <DayPlanItem>[
      ...List<DayPlanItem>.from(pending)
        ..sort((a, b) => _priorityRank(a.priority).compareTo(_priorityRank(b.priority))),
      ...List<DayPlanItem>.from(completed)
        ..sort((a, b) => _priorityRank(a.priority).compareTo(_priorityRank(b.priority))),
    ];
    if (allTodos.isEmpty) return const SizedBox.shrink();

    const groupKey = 'todos';
    final isCollapsed = _collapsedActivityGroups.contains(groupKey);
    final chips = allTodos
        .map(
          (task) => _CustomTaskChip(
            key: ValueKey('custom_${task.id}'),
            item: task,
            isV2: _useActivityV2,
            onTap: () {
              if (!task.isCompleted) {
                PartyCelebrationOverlay.show(context);
              }
              controller.toggleCustomTask(task);
            },
          ),
        )
        .toList();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
        border: Border.all(color: AppTheme.borderColor(context), width: 1),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor(context),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              setState(() {
                if (isCollapsed) {
                  _collapsedActivityGroups.remove(groupKey);
                } else {
                  _collapsedActivityGroups.add(groupKey);
                }
              });
            },
            borderRadius: BorderRadius.circular(AppTheme.smallBorderRadius),
            child: SizedBox(
              height: 28,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.checklist_rounded,
                        color: AppTheme.primaryColor,
                        size: 16,
                      ),
                      const HGapSm(),
                      Text(
                        'TODOS',
                        style: AppTheme.bodySmall.copyWith(
                          color: AppTheme.textPrimaryColor(context),
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          fontSize: 12,
                        ),
                      ),
                      const HGapSm(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppTheme.subtleFillColor(context),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.borderColor(context),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          '${pending.length}/${allTodos.length}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondaryColor(context),
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  AnimatedRotation(
                    turns: isCollapsed ? 0.0 : 0.25,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeInOut,
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppTheme.textSecondaryColor(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!isCollapsed) ...[
            const VGapSm(),
            if (_useActivityV2)
              Column(
                children: [
                  for (int i = 0; i < chips.length; i += 2) ...[
                    if (i > 0) const VGapSm(),
                    Row(
                      children: [
                        Expanded(child: chips[i]),
                        const HGapSm(),
                        Expanded(
                          child: i + 1 < chips.length
                              ? chips[i + 1]
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ],
                ],
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: chips,
              ),
          ],
        ],
      ),
    );
  }

  static const List<Color> _activityPastelPalette = [
    Color(0xFF3B82F6),
    Color(0xFF22C55E),
    Color(0xFFA855F7),
    Color(0xFFD97706),
    Color(0xFF14B8A6),
    Color(0xFFEC4899),
  ];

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
      for (int i = 0; i < activities.length; i++)
        (
          rank: _priorityRank(priorityMap[activities[i].id]),
          chip: Builder(
            builder: (context) {
              final activity = activities[i];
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
                pastelColor:
                    _activityPastelPalette[i % _activityPastelPalette.length],
                isV2: _useActivityV2,
                onTap: () {
                  if (_selectedActivityIds.value.isNotEmpty &&
                      !isCompletedList) {
                    final newSet =
                        Set<String>.from(_selectedActivityIds.value);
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
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (sheetContext) => ActivityCheckInSheet(
                            activity: activity,
                            subtasksReadOnly: true,
                            onSkip: () =>
                                _executeSkipActivity(context, activity),
                          ),
                        );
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
            isV2: _useActivityV2,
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
        final groupKey = isSkippedList
            ? 'skipped'
            : (isCompletedList ? 'completed' : 'active');
        final isCollapsed = _collapsedActivityGroups.contains(groupKey);
        final totalCount = entries.length;

        return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
        border: Border.all(
          color: isSkippedList
              ? AppTheme.warningColor.withValues(alpha: 0.25)
              : (isCompletedList
                  ? AppTheme.successColor.withValues(alpha: 0.25)
                  : AppTheme.borderColor(context)),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor(context),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              setState(() {
                if (isCollapsed) {
                  _collapsedActivityGroups.remove(groupKey);
                } else {
                  _collapsedActivityGroups.add(groupKey);
                }
              });
            },
            borderRadius: BorderRadius.circular(AppTheme.smallBorderRadius),
            child: SizedBox(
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
                        size: 15,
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
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          fontSize: 12,
                        ),
                      ),
                      const HGapSm(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppTheme.subtleFillColor(context),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.borderColor(context),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          '$totalCount',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textSecondaryColor(context),
                            height: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isCompletedList && !isSkippedList && hasSelection) ...[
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
                        const HGapXs(),
                      ],
                      if (isSkippedList && hasSelection) ...[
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
                        const HGapXs(),
                      ],
                      if (!isCompletedList && !isSkippedList) ...[
                        GestureDetector(
                          onTap: () =>
                              setState(() => _useActivityV2 = !_useActivityV2),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppTheme.subtleFillColor(context),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: AppTheme.borderColor(context),
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _useActivityV2
                                      ? Icons.grid_view_rounded
                                      : Icons.wrap_text_rounded,
                                  size: 12,
                                  color: AppTheme.textSecondaryColor(context),
                                ),
                                const HGapXs(),
                                Text(
                                  _useActivityV2 ? 'v2' : 'v1',
                                  style: AppTheme.bodySmall.copyWith(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color:
                                        AppTheme.textSecondaryColor(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const HGapXs(),
                      ],
                      AnimatedRotation(
                        turns: isCollapsed ? 0.0 : 0.25,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeInOut,
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppTheme.textSecondaryColor(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (!isCollapsed) ...[
            const VGapSm(),
            if (_useActivityV2)
              Column(
                children: [
                  for (int i = 0; i < entries.length; i += 2) ...[
                    if (i > 0) const VGapSm(),
                    Row(
                      children: [
                        Expanded(child: entries[i].chip),
                        const HGapSm(),
                        Expanded(
                          child: i + 1 < entries.length
                              ? entries[i + 1].chip
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ],
                ],
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: entries.map((e) => e.chip).toList(),
              ),
          ],
        ],
      ),
    );
    });
  }





  void _handleSkipSelected(BuildContext context, List<Activity> sectionActivities) {
    final selectedIds = _selectedActivityIds.value;
    final selected = sectionActivities.where((a) => selectedIds.contains(a.id)).toList();

    for (var activity in selected) {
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

  void _openRulesSecretsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const RulesSecretsSheet(),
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

class _DashboardMenuCard extends StatelessWidget {
  final VoidCallback onNotesTap;

  const _DashboardMenuCard({
    required this.onNotesTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
        border: Border.all(color: AppTheme.borderColor(context)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor(context),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: _MenuTile(
        icon: Icons.lock_outline_rounded,
        iconColor: AppTheme.primaryColor,
        iconBgColor: AppTheme.primaryColor.withValues(alpha: 0.12),
        title: 'Personal Notes',
        onTap: onNotesTap,
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBgColor;
  final String title;
  final int badgeCount;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.iconColor,
    required this.iconBgColor,
    required this.title,
    required this.onTap,
    this.badgeCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Icon(icon, color: iconColor, size: 17),
              ),
              const HGapSm(),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimaryColor(context),
                  ),
                ),
              ),
              if (badgeCount > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppTheme.errorColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const HGapSm(),
              ],
              Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textMutedColor(context),
                size: 18,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomTaskChip extends StatelessWidget {
  final DayPlanItem item;
  final VoidCallback onTap;
  final bool isV2;

  const _CustomTaskChip({
    super.key,
    required this.item,
    required this.onTap,
    this.isV2 = false,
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

    final bool isDark = AppTheme.isDarkMode(context);
    final bool hasEmoji =
        item.symbolValue != null && item.symbolValue!.isNotEmpty;

    if (!isV2) {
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
              if (hasEmoji) ...[
                HourLogLabelConfig.buildSymbol(
                  item.symbolValue!,
                  size: 13,
                  color: accentColor,
                ),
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
                    decoration:
                        isCompleted ? TextDecoration.lineThrough : null,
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

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: accentColor.withValues(
            alpha: isDark
                ? (isCompleted ? 0.18 : 0.13)
                : (isCompleted ? 0.12 : 0.085),
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isCompleted
                ? accentColor.withValues(alpha: 0.28)
                : Colors.transparent,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            if (hasEmoji)
              HourLogLabelConfig.buildSymbol(
                item.symbolValue!,
                size: 22,
                color: accentColor,
              )
            else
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
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isCompleted
                      ? AppTheme.textSecondaryColor(context)
                      : AppTheme.textPrimaryColor(context),
                  decoration: isCompleted ? TextDecoration.lineThrough : null,
                  fontSize: 12.5,
                  height: 1.2,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (hasEmoji && isCompleted) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.check_circle_rounded,
                color: AppTheme.successColor,
                size: 16,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
