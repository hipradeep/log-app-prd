import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import '../widgets/full_screen_page.dart';
import '../widgets/app_spacers.dart';
import '../widgets/app_icons.dart';
import '../widgets/app_text_action_button.dart';
import '../models/activity.dart';
import '../models/check_in.dart';
import '../models/hour_log_entry.dart';
import '../models/task.dart';
import '../controllers/activity_details_controller.dart';
import '../widgets/app_provider.dart';
import '../services/activity_service.dart';
import '../services/hour_log_service.dart';
import '../services/service_locator.dart';
import '../widgets/activity_streak_card.dart';
import '../widgets/expandable_description.dart';
import '../widgets/restart_activity_sheet.dart';
import 'activity_streak_history_screen.dart';
import 'manage_labels_screen.dart';
import 'add_activity_screen.dart';

class ActivityDetailsScreen extends StatefulWidget {
  final String activityId;
  final bool showEditIcon;

  const ActivityDetailsScreen({
    super.key,
    required this.activityId,
    this.showEditIcon = true,
  });

  @override
  State<ActivityDetailsScreen> createState() => _ActivityDetailsScreenState();
}

class _ActivityDetailsScreenState extends State<ActivityDetailsScreen> {
  final ActivityService _activityService = getIt<ActivityService>();
  late final ActivityDetailsController _controller;
  late final Stream<List<HourLogEntry>> _hourLogsStream;

  @override
  void initState() {
    super.initState();
    _controller = ActivityDetailsController(activityId: widget.activityId);
    _hourLogsStream = getIt<HourLogService>().getHourLogsStream();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _getRepeatDaysLabel(List<int> days) {
    const dayLabelsShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    if (days.length == 7) return 'Every day';
    return days.map((d) => dayLabelsShort[d - 1][0]).join(', ');
  }

  String _formatScheduledTime(String timeStr) {
    try {
      final parts = timeStr.split(':');
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final t = TimeOfDay(hour: hour, minute: minute);
      final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
      final m = t.minute.toString().padLeft(2, '0');
      final period = t.period == DayPeriod.am ? 'AM' : 'PM';
      return '$h:$m $period';
    } catch (_) {
      return timeStr;
    }
  }

  String _getTrackingTypeLabel(String trackingType) {
    switch (trackingType) {
      case 'multiple':
        return 'Multiple Tasks';
      case 'single':
      default:
        return 'Single Habit';
    }
  }

  IconData _getTrackingTypeIcon(String trackingType) {
    switch (trackingType) {
      case 'multiple':
        return Icons.repeat_rounded;
      case 'single':
      default:
        return Icons.bolt_rounded;
    }
  }

  Color _getTrackingTypeColor(String trackingType) {
    switch (trackingType) {
      case 'multiple':
        return AppTheme.secondaryColor;
      case 'single':
      default:
        return AppTheme.primaryColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // CRITICAL: Registers this component to rebuild on theme switch
    return AppProvider<ActivityDetailsController>(
      notifier: _controller,
      child: Builder(
        builder: (context) {
          final controller = AppProvider.watch<ActivityDetailsController>(context);
          if (controller.isLoading) {
            return Scaffold(
              body: Center(
                child: CircularProgressIndicator(color: AppTheme.primaryColor),
              ),
            );
          }
          if (controller.errorMessage != null) {
            return Scaffold(
              body: Center(
                child: Text(
                  'Error loading activity: ${controller.errorMessage}',
                  style: TextStyle(color: AppTheme.errorColor),
                ),
              ),
            );
          }
          final activity = controller.activity;
          if (activity == null) {
            return Scaffold(
              body: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Activity not found',
                      style: TextStyle(color: AppTheme.textPrimaryColor(context)),
                    ),
                    const VGapMd(),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Go Back'),
                    ),
                  ],
                ),
              ),
            );
          }

          return _buildDetailsScreen(activity, controller.checkIns, controller.tasks);
        },
      ),
    );
  }

  Widget _buildDetailsScreen(Activity activity, List<CheckIn> checkIns, List<Task> tasks) {
    final typeColor = _getTrackingTypeColor(activity.trackingType);
    final typeIcon = _getTrackingTypeIcon(activity.trackingType);

    return FullScreenPage(
      showScaffold: true,
      isScrollable: true,
      title: 'Activity Details',
      showBackButton: true,
      actions: (widget.showEditIcon && activity.isActive)
          ? [
              AppTextActionButton(
                label: 'Edit',
                onPressed: () => _navigateToEditActivity(activity),
              ),
            ]
          : null,
      children: [
        // 1. Clean Header (Emoji/Icon + Title + Badges)
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: typeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: typeColor.withValues(alpha: 0.25)),
              ),
              child: activity.symbolValue != null && activity.symbolValue!.isNotEmpty
                  ? HourLogLabelConfig.buildSymbol(
                      activity.symbolValue!,
                      size: 26,
                      color: typeColor,
                    )
                  : Icon(typeIcon, color: typeColor, size: 24),
            ),
            const HGapMd(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    activity.name,
                    style: AppTheme.headingMedium.copyWith(fontSize: 22),
                  ),
                  const VGapXs(),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: typeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _getTrackingTypeLabel(activity.trackingType).toUpperCase(),
                          style: TextStyle(
                            color: typeColor,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_rounded, size: 12, color: Color(0xFFB45309)),
                            const SizedBox(width: 3),
                            Text(
                              '+${activity.points}',
                              style: const TextStyle(
                                color: Color(0xFFB45309),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!activity.isActive)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'INACTIVE',
                            style: TextStyle(
                              color: AppTheme.textSecondaryColor(context),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),

        if (activity.description != null && activity.description!.isNotEmpty) ...[
          const VGapMd(),
          ExpandableDescription(
            text: activity.description!,
            style: AppTheme.bodyMedium.copyWith(
              color: AppTheme.textSecondaryColor(context),
              fontSize: 13.5,
            ),
          ),
        ],

        const VGapLg(),

        // 2. Streak & Progress (Active vs Inactive)
        if (activity.isActive)
          RepaintBoundary(
            child: ActivityStreakCard(
              activity: activity,
              checkIns: checkIns,
              tasks: tasks,
            ),
          )
        else
          _InactiveMaxStreakCard(
            activity: activity,
            checkIns: checkIns,
            tasks: tasks,
          ),

        const VGapLg(),

        // 3. Tasks Checklist Section
        if (activity.hasSubTasks) ...[
          _buildTaskListSection(activity, tasks),
          const VGapLg(),
        ],

        // 4. Schedule & Settings (borderless clean rows)
        _buildScheduleDetailsCard(activity),

        // 5. Monthly Calendar + View All (+ Start Again when inactive)
        const VGapLg(),
        _ActivityMonthCalendarSection(
          activity: activity,
          checkIns: checkIns,
          tasks: tasks,
          onStartAgain: activity.isActive
              ? null
              : () => _startActivityAgain(activity),
        ),

        const VGapXxl(),
      ],
    );
  }

  Widget _buildScheduleDetailsCard(Activity activity) {
    final start = activity.startDate;
    final end = activity.endDate;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.borderColor(context).withValues(alpha: 0.7),
        ),
      ),
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.settings_rounded,
              color: AppTheme.primaryAccentColor(context),
              size: 16,
            ),
            const HGapSm(),
            Text(
              'SCHEDULE & SETTINGS'.toUpperCase(),
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.primaryAccentColor(context),
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const VGapSm(),
        const VGapXs(),
        _buildDetailRow(
          icon: Icons.calendar_today_rounded,
          label: 'Repeat Days',
          value: _getRepeatDaysLabel(activity.repeatDays),
        ),
        if (activity.scheduledTime != null) ...[
          Divider(color: AppTheme.borderColor(context).withValues(alpha: 0.5), height: 14),
          _buildDetailRow(
            icon: Icons.access_time_rounded,
            label: 'Reminder Time',
            value: _formatScheduledTime(activity.scheduledTime!),
          ),
        ],
        if (start != null || end != null) ...[
          Divider(color: AppTheme.borderColor(context).withValues(alpha: 0.5), height: 14),
          _buildDetailRow(
            icon: Icons.date_range_rounded,
            label: 'Start Date',
            value: start != null ? DateFormat('MMM d, yyyy').format(start) : 'Not set',
          ),
          Divider(color: AppTheme.borderColor(context).withValues(alpha: 0.5), height: 14),
          _buildDetailRow(
            icon: Icons.event_rounded,
            label: 'End Date',
            value: end != null ? DateFormat('MMM d, yyyy').format(end) : 'Ongoing',
          ),
        ],
        Divider(color: AppTheme.borderColor(context).withValues(alpha: 0.5), height: 14),
        _buildDetailRow(
          icon: Icons.notifications_active_rounded,
          label: 'Reminder Enabled',
          value: activity.reminderEnabled ? 'Yes' : 'No',
        ),
        Divider(color: AppTheme.borderColor(context).withValues(alpha: 0.5), height: 14),
        _buildDetailRow(
          icon: Icons.stars_rounded,
          label: 'Base Reward',
          value: '+${activity.points} XP',
        ),
        if (activity.isPomodoroFocusEnabled) ...[
          Divider(color: AppTheme.borderColor(context).withValues(alpha: 0.5), height: 14),
          _buildDetailRow(
            icon: Icons.timer_rounded,
            label: 'Focus Duration',
            value: '${activity.focusDuration} min',
          ),
        ],
        if (activity.defaultDurationMinutes != null) ...[
          Divider(color: AppTheme.borderColor(context).withValues(alpha: 0.5), height: 14),
          _buildDetailRow(
            icon: Icons.schedule_rounded,
            label: 'Default Log Duration',
            value: activity.defaultDurationMinutes! < 60
                ? '${activity.defaultDurationMinutes} min'
                : '${activity.defaultDurationMinutes! ~/ 60}h',
          ),
          Divider(color: AppTheme.borderColor(context).withValues(alpha: 0.5), height: 14),
          StreamBuilder<List<HourLogEntry>>(
            stream: _hourLogsStream,
            builder: (context, snapshot) {
              int totalMinutes = 0;
              final entries = snapshot.data ?? const <HourLogEntry>[];
              for (final e in entries) {
                if (e.activityId == activity.id && e.durationMinutes > 0) {
                  totalMinutes += e.durationMinutes;
                }
              }
              final h = totalMinutes ~/ 60;
              final m = totalMinutes % 60;
              final formatted = h == 0
                  ? '${m}m'
                  : (m == 0 ? '${h}h' : '${h}h ${m.toString().padLeft(2, '0')}m');
              return _buildDetailRow(
                icon: Icons.hourglass_bottom_rounded,
                label: 'Logged Hours',
                value: formatted,
              );
            },
          ),
        ],
      ],
    ),
    );
  }

  // ignore: unused_element
  Widget _buildDateRangeProgressCard(Activity activity) {
    final start = activity.startDate;
    final end = activity.endDate;
    if (start == null || end == null) return const SizedBox.shrink();

    final today = DateTime.now();
    final startMidnight = DateTime(start.year, start.month, start.day);
    final endMidnight = DateTime(end.year, end.month, end.day);
    final todayMidnight = DateTime(today.year, today.month, today.day);

    final totalDays = endMidnight.difference(startMidnight).inDays + 1;
    if (totalDays <= 0) return const SizedBox.shrink();

    int elapsedDays = todayMidnight.difference(startMidnight).inDays + 1;
    if (todayMidnight.isBefore(startMidnight)) {
      elapsedDays = 0;
    } else if (todayMidnight.isAfter(endMidnight)) {
      elapsedDays = totalDays;
    }

    final progressPercent = (elapsedDays / totalDays).clamp(0.0, 1.0);
    final percent = (progressPercent * 100).toInt();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.borderColor(context),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.date_range_rounded,
                color: AppTheme.primaryAccentColor(context),
                size: 16,
              ),
              const HGapSm(),
              Text(
                'DATE RANGE PROGRESS'.toUpperCase(),
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.primaryAccentColor(context),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const VGapSm(),
          Container(
            height: 6,
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppTheme.borderColor(context),
              borderRadius: BorderRadius.circular(3),
            ),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: progressPercent,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.primaryColor, AppTheme.primaryLight],
                  ),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
          const VGapSm(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Day $elapsedDays of $totalDays elapsed',
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                '$percent%',
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.primaryAccentColor(context),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTaskListSection(Activity activity, List<Task> tasks) {
    List<Widget> taskWidgets = [];

    if (activity.trackingType == 'multiple') {
      for (var template in activity.subTaskTemplates) {
        final parts = template.split('|');
        final title = parts.first;
        final timeStr = parts.length > 1 ? parts.last : null;
        final formattedTime = timeStr != null ? _formatScheduledTime(timeStr) : null;

        taskWidgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4), // Compact: reduced vertical padding
            child: Row(
              children: [
                Icon(
                  Icons.circle,
                  size: 6, // Compact: reduced icon dot size
                  color: AppTheme.secondaryColor.withValues(alpha: 0.6),
                ),
                const HGapSm(), // Compact: reduced horizontal gap
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: AppTheme.textPrimaryColor(context),
                      fontSize: 13, // Compact: stepped down size
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (formattedTime != null) ...[
                  const HGapSm(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 10,
                          color: AppTheme.primaryAccentColor(context), // Contrast: primaryAccentColor instead of primaryLight
                        ),
                        const SizedBox(width: 4),
                        Text(
                          formattedTime,
                          style: TextStyle(
                            color: AppTheme.primaryAccentColor(context), // Contrast: primaryAccentColor instead of primaryLight
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }
    }

    if (taskWidgets.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.playlist_add_check_rounded,
              color: AppTheme.primaryAccentColor(context),
              size: 16,
            ),
            const HGapSm(),
            Text(
              'Tasks List'.toUpperCase(),
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.primaryAccentColor(context),
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const VGapSm(),
        for (var i = 0; i < taskWidgets.length; i++) ...[
          taskWidgets[i],
          if (i != taskWidgets.length - 1)
            Divider(
              color: AppTheme.borderColor(context).withValues(alpha: 0.5),
              height: 14,
            ),
        ],
      ],
    );
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.6)),
        const HGapSm(),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: AppTheme.bodyMedium.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                  fontSize: 13,
                ),
              ),
              const HGapMd(),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: AppTheme.bodyMedium.copyWith(
                    color: AppTheme.textPrimaryColor(context),
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }



  // ignore: unused_element
  Widget _buildHistoryTimeline(Activity activity, List<CheckIn> checkIns, List<Task> tasks) {
    final List<DateTime> last7Days = List.generate(7, (index) {
      final date = DateTime.now().subtract(Duration(days: index));
      return DateTime(date.year, date.month, date.day);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconSm(Icons.history_rounded, color: AppTheme.textSecondaryColor(context)),
            const HGapSm(),
            Text(
              '1-Week History Timeline'.toUpperCase(),
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.textSecondaryColor(context),
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const VGapSm(), // Compact: reduced from VGapMd
        ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: last7Days.length,
          itemBuilder: (context, index) {
            final day = last7Days[index];
            final isLast = index == last7Days.length - 1;

            final dayCheckIns = checkIns.where((c) {
              return c.timestamp.year == day.year &&
                  c.timestamp.month == day.month &&
                  c.timestamp.day == day.day &&
                  c.checked;
            }).toList();

            final bool hasActivity = dayCheckIns.isNotEmpty;

            String dayLabel;
            final now = DateTime.now();
            final today = DateTime(now.year, now.month, now.day);
            final yesterday = today.subtract(const Duration(days: 1));

            if (day == today) {
              dayLabel = 'Today';
            } else if (day == yesterday) {
              dayLabel = 'Yesterday';
            } else {
              dayLabel = DateFormat('EEEE, MMM d').format(day);
            }

            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: 18, // Compact: reduced timeline dot size from 20
                        height: 18,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hasActivity
                              ? AppTheme.successColor.withValues(alpha: 0.15)
                              : AppTheme.subtleFillColor(context),
                          border: Border.all(
                            color: hasActivity
                                ? AppTheme.successColor
                                : AppTheme.borderColor(context),
                            width: 2,
                          ),
                        ),
                        child: hasActivity
                            ? const Icon(Icons.check, size: 10, color: AppTheme.successColor) // Compact: reduced icon size
                            : null,
                      ),
                      if (!isLast)
                        Expanded(
                          child: Container(
                            width: 2,
                            color: AppTheme.borderColor(context),
                            margin: const EdgeInsets.symmetric(vertical: 4),
                          ),
                        ),
                    ],
                  ),
                  const HGapMd(),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10), // Compact: reduced from 16
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), // Compact: reduced from 14
                        decoration: BoxDecoration(
                          color: hasActivity
                              ? AppTheme.successColor.withValues(alpha: 0.03)
                              : AppTheme.surface(context).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12), // Compact: matched standard border radius
                          border: Border.all(
                            color: hasActivity
                                ? AppTheme.successColor.withValues(alpha: 0.15)
                                : AppTheme.borderColor(context),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  dayLabel,
                                  style: TextStyle(
                                    color: hasActivity ? AppTheme.textPrimaryColor(context) : AppTheme.textSecondaryColor(context),
                                    fontWeight: hasActivity ? FontWeight.bold : FontWeight.w500,
                                    fontSize: 13, // Compact: stepped down size
                                  ),
                                ),
                                if (hasActivity)
                                  Text(
                                    activity.trackingType == 'multiple'
                                        ? '${dayCheckIns.length} task(s) logged'
                                        : 'Completed',
                                    style: TextStyle(
                                      color: hasActivity ? AppTheme.successColor : AppTheme.textSecondaryColor(context),
                                      fontSize: 10, // Compact: micro scale
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                            if (hasActivity && activity.trackingType == 'multiple') ...[
                              const VGapSm(),
                              Wrap(
                                spacing: 4, // Compact: reduced spacing
                                runSpacing: 4,
                                children: dayCheckIns.map((c) {
                                  final name = c.subTaskName ?? 'Task';
                                  final cleanName = name.contains('|') ? name.split('|').first : name;
                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3), // Compact: tighter tag padding
                                    decoration: BoxDecoration(
                                      color: AppTheme.primaryColor.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(6), // Compact: matched border radius
                                      border: Border.all(
                                        color: AppTheme.primaryColor.withValues(alpha: 0.2),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      cleanName,
                                      style: TextStyle(
                                        color: AppTheme.primaryAccentColor(context), // Contrast: primaryAccentColor instead of primaryLight
                                        fontSize: 10, // Compact: stepped down size
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ] else if (hasActivity && activity.trackingType == 'single') ...[
                              const VGapSm(),
                              Wrap(
                                spacing: 4, // Compact: reduced spacing
                                runSpacing: 4,
                                children: dayCheckIns.map((c) {
                                  final timeStr = DateFormat('h:mm a').format(c.timestamp);
                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3), // Compact: tighter tag padding
                                    decoration: BoxDecoration(
                                      color: AppTheme.successColor.withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(6), // Compact: matched border radius
                                      border: Border.all(
                                        color: AppTheme.successColor.withValues(alpha: 0.2),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      'Checked at $timeStr',
                                      style: const TextStyle(
                                        color: AppTheme.successColor,
                                        fontSize: 10, // Compact: stepped down size
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ] else ...[
                              const VGapXs(),
                              Text(
                                'No activity logged',
                                style: AppTheme.bodySmall.copyWith(
                                  color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.4),
                                  fontSize: 11, // Compact: stepped down size
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }






  Future<bool> _restartActivityWithSheet(Activity activity) async {
    final selection = await RestartActivitySheet.show(context);
    if (selection == null) return false;
    await _activityService.restartActivity(
      activity.id,
      startDate: selection.startDate,
      endDate: selection.endDate,
    );
    return true;
  }

  Future<void> _startActivityAgain(Activity activity) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final restarted = await _restartActivityWithSheet(activity);
      if (restarted && mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('"${activity.name}" is active again.')),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Failed to start activity: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    }
  }

  void _navigateToEditActivity(Activity activity) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddActivityScreen(
          onAdd: (name, trackingType, targetCount, {
            List<int> repeatDays = const [1, 2, 3, 4, 5, 6, 7],
            String? scheduledTime,
            DateTime? startDate,
            DateTime? endDate,
            List<String> subTaskTemplates = const [],
            String? description,
            bool reminderEnabled = true,
            double weight = 1.0,
            int points = 10,
            int focusDuration = 25,
            int? defaultDurationMinutes,
            bool isPomodoroFocusEnabled = false,
            String? symbolType,
            String? symbolValue,
          }) {},
          initialActivity: activity,
          onEdit: (name, trackingType, targetCount, {
            List<int> repeatDays = const [1, 2, 3, 4, 5, 6, 7],
            String? scheduledTime,
            DateTime? startDate,
            DateTime? endDate,
            List<String> subTaskTemplates = const [],
            String? description,
            bool reminderEnabled = true,
            double weight = 1.0,
            int points = 10,
            int focusDuration = 25,
            int? defaultDurationMinutes,
            bool isPomodoroFocusEnabled = false,
            String? symbolType,
            String? symbolValue,
          }) async {
            final messenger = ScaffoldMessenger.of(context);
            try {
              await _activityService.updateActivity(
                activity.id, name, trackingType, targetCount,
                repeatDays: repeatDays,
                scheduledTime: scheduledTime,
                startDate: startDate,
                endDate: endDate,
                subTaskTemplates: subTaskTemplates,
                description: description,
                reminderEnabled: reminderEnabled,
                weight: weight,
                points: points,
                focusDuration: focusDuration,
                defaultDurationMinutes: defaultDurationMinutes,
                isPomodoroFocusEnabled: isPomodoroFocusEnabled,
                symbolType: symbolType,
                symbolValue: symbolValue,
              );
              messenger.showSnackBar(
                const SnackBar(content: Text('Activity updated in Firestore.')),
              );
            } catch (e) {
              messenger.showSnackBar(
                SnackBar(content: Text('Failed to update activity: $e'), backgroundColor: AppTheme.errorColor),
              );
            }
          },
          onDelete: () async {
            final navigator = Navigator.of(context);
            final deleted = await _confirmDeleteActivity(activity);
            if (deleted) {
              // Pop the AddActivityScreen first
              navigator.pop();
              // Pop the ActivityDetailsScreen since the activity is deleted
              navigator.pop();
            }
          },
          onToggleActive: () async {
            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            try {
              if (activity.isActive) {
                await _activityService.toggleActivity(activity.id, false);
              } else {
                final restarted = await _restartActivityWithSheet(activity);
                if (!restarted) return;
              }
              navigator.pop(); // close AddActivityScreen
            } catch (e) {
              messenger.showSnackBar(
                SnackBar(content: Text('Failed to update activity: $e'), backgroundColor: AppTheme.errorColor),
              );
            }
          },
          onPause: (resumeAt) async {
            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            try {
              await _activityService.toggleActivity(
                activity.id,
                false,
                resumeAt: resumeAt,
              );
              navigator.pop(); // close AddActivityScreen
            } catch (e) {
              messenger.showSnackBar(
                SnackBar(content: Text('Failed to pause activity: $e'), backgroundColor: AppTheme.errorColor),
              );
            }
          },
        ),
      ),
    );
  }

  Future<bool> _confirmDeleteActivity(Activity activity) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface(context),
        title: Text('Delete "${activity.name}"?', style: AppTheme.headingSmall),
        content: const Text('Are you sure you want to delete this activity? All associated daily progress will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: AppTheme.bodyMedium),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: AppTheme.errorColor)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _activityService.deleteActivity(activity.id);
        messenger.showSnackBar(
          const SnackBar(content: Text('Activity deleted from Firestore.')),
        );
        return true;
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(content: Text('Failed to delete activity: $e'), backgroundColor: AppTheme.errorColor),
        );
        return false;
      }
    }
    return false;
  }
}

class _InactiveMaxStreakCard extends StatelessWidget {
  final Activity activity;
  final List<CheckIn> checkIns;
  final List<Task> tasks;

  const _InactiveMaxStreakCard({
    required this.activity,
    required this.checkIns,
    required this.tasks,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dailyProgress =
        ActivityStreakCard.buildDailyProgressMap(activity, checkIns, tasks);
    final skippedDays = ActivityStreakCard.buildSkippedDaysSet(checkIns);
    final (_, maxStreak) = ActivityStreakCard.computeStreaks(
      activity,
      checkIns,
      tasks,
      dailyProgress,
      today,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderColor(context)),
      ),
      child: Row(
        children: [
          StreakFlameBadge(days: maxStreak),
          const HGapMd(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MAX STREAK',
                  style: AppTheme.bodySmall.copyWith(
                    color: AppTheme.textSecondaryColor(context),
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                    fontSize: 10.5,
                  ),
                ),
                const VGapXs(),
                Text(
                  '$maxStreak ${maxStreak == 1 ? 'day' : 'days'}',
                  style: TextStyle(
                    color: AppTheme.primaryAccentColor(context),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (activity.pausedAt != null) ...[
                  const VGapXs(),
                  Text(
                    'Paused on ${DateFormat('MMM d, yyyy').format(activity.pausedAt!)}',
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.textSecondaryColor(context),
                      fontSize: 11.5,
                    ),
                  ),
                ],
                if (activity.resumeAt != null) ...[
                  const VGapXs(),
                  Text(
                    'Auto-resumes on ${DateFormat('MMM d, yyyy').format(activity.resumeAt!)}',
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.primaryAccentColor(context),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityMonthCalendarSection extends StatelessWidget {
  final Activity activity;
  final List<CheckIn> checkIns;
  final List<Task> tasks;
  final VoidCallback? onStartAgain;

  const _ActivityMonthCalendarSection({
    required this.activity,
    required this.checkIns,
    required this.tasks,
    this.onStartAgain,
  });

  static final DateFormat _monthLabelFormat = DateFormat('MMMM yyyy');

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final refDate = (!activity.isActive && activity.pausedAt != null)
        ? activity.pausedAt!
        : today;
    final targetMonth = DateTime(refDate.year, refDate.month, 1);
    final dailyProgress =
        ActivityStreakCard.buildDailyProgressMap(activity, checkIns, tasks);
    final skippedDays = ActivityStreakCard.buildSkippedDaysSet(checkIns);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              activity.isActive
                  ? Icons.calendar_month_rounded
                  : Icons.pause_circle_rounded,
              color: AppTheme.primaryAccentColor(context),
              size: 16,
            ),
            const HGapSm(),
            Text(
              activity.isActive ? 'THIS MONTH' : 'PAUSED MONTH',
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.primaryAccentColor(context),
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const VGapSm(),
        RepaintBoundary(
          child: ActivityMonthCalendarCard(
            monthDate: targetMonth,
            monthLabel: _monthLabelFormat.format(targetMonth),
            today: today,
            dailyProgress: dailyProgress,
            skippedDays: skippedDays,
          ),
        ),
        const VGapXs(),
        SizedBox(
          width: double.infinity,
          child: TextButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ActivityStreakHistoryScreen(
                    activity: activity,
                    checkIns: checkIns,
                    tasks: tasks,
                  ),
                ),
              );
            },
            icon: Text(
              'View All Months',
              style: TextStyle(
                color: AppTheme.primaryAccentColor(context),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            label: Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: AppTheme.primaryAccentColor(context),
            ),
          ),
        ),
        if (onStartAgain != null) ...[
          const VGapSm(),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onStartAgain,
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: const Text('Start Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}


