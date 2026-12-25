import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import 'app_spacers.dart';
import 'app_icons.dart';
import 'expandable_description.dart';
import '../models/activity.dart';
import '../models/check_in.dart';
import '../models/task.dart';
import '../screens/activity_details_screen.dart';
import '../screens/manage_labels_screen.dart';
import '../services/activity_service.dart';
import '../services/check_in_service.dart';
import 'activity_streak_card.dart';
import 'log_hours_sheet.dart';
import 'party_celebration_overlay.dart';
import 'app_toast.dart';

class ActivityCheckInSheet extends StatefulWidget {
  final Activity activity;
  final DateTime? selectedDate;

  /// Disables the check-in controls while still showing the day's state.
  final bool subtasksReadOnly;

  /// When provided, a "Skip for today" button is shown.
  final VoidCallback? onSkip;

  const ActivityCheckInSheet({
    super.key,
    required this.activity,
    this.selectedDate,
    this.subtasksReadOnly = false,
    this.onSkip,
  });

  @override
  State<ActivityCheckInSheet> createState() => _ActivityCheckInSheetState();
}

class _ActivityCheckInSheetState extends State<ActivityCheckInSheet> {
  final ActivityService _activityService = ActivityService();
  final CheckInService _checkInService = CheckInService();
  final DateTime _now = DateTime.now();
  late Stream<List<CheckIn>> _checkInsStream;
  late Stream<List<Task>> _tasksStream;
  late final DateTime _targetDate;

  bool _isToday(DateTime date) {
    return date.day == _targetDate.day && date.month == _targetDate.month && date.year == _targetDate.year;
  }

  bool _isLogAllowed({bool skipped = false}) {
    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final yesterdayMidnight = todayMidnight.subtract(const Duration(days: 1));
    final targetMidnight = DateTime(_targetDate.year, _targetDate.month, _targetDate.day);
    // Past skipped days are locked (undo is only possible on the same day).
    if (skipped && targetMidnight.isBefore(todayMidnight)) return false;
    return !targetMidnight.isAfter(todayMidnight) && !targetMidnight.isBefore(yesterdayMidnight);
  }

  bool _isTargetDaySkipped(List<CheckIn> checkIns) =>
      checkIns.any((c) => _isToday(c.timestamp) && c.skipped);

  bool get _isTargetToday {
    final now = DateTime.now();
    return _targetDate.year == now.year &&
        _targetDate.month == now.month &&
        _targetDate.day == now.day;
  }

  void _undoSkip(List<CheckIn> checkIns) {
    final skips = checkIns.where((c) => _isToday(c.timestamp) && c.skipped).toList();
    if (skips.isEmpty) return;
    AppToast.show(
      context: context,
      message: 'Skip removed - back to normal',
      backgroundColor: AppTheme.successColor,
    );
    // Close immediately; the skip records are deleted in the background.
    Navigator.pop(context);
    for (final c in skips) {
      _checkInService.deleteCheckIn(c.id).catchError((Object e) {
        debugPrint('Failed to undo skip: $e');
      });
    }
  }

  String _getDayLabel() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final target = DateTime(_targetDate.year, _targetDate.month, _targetDate.day);
    if (target == today) {
      return 'today';
    } else if (target == yesterday) {
      return 'yesterday';
    } else {
      return 'for this day';
    }
  }

  String _getDayLabelCapitalized() {
    final label = _getDayLabel();
    if (label == 'today') return 'Today';
    if (label == 'yesterday') return 'Yesterday';
    return 'For This Day';
  }

  @override
  void initState() {
    super.initState();
    _targetDate = widget.selectedDate ?? DateTime.now();
    _checkInsStream = _checkInService.getCheckInsStreamForActivity(widget.activity.id);
    _tasksStream = _activityService.getTasksForActivityStream(widget.activity.id);
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: RepaintBoundary(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          child: Material(
            color: AppTheme.background(context).withValues(alpha: 0.97),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            clipBehavior: Clip.antiAlias,
            elevation: 8,
            shadowColor: AppTheme.shadowColor(context),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                border: Border.all(color: AppTheme.borderColor(context), width: 1),
              ),
              child: StreamBuilder<List<CheckIn>>(
              stream: _checkInsStream,
              initialData: const <CheckIn>[],
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Error loading history', style: TextStyle(color: AppTheme.errorColor)),
                  );
                }
                final checkIns = snapshot.data ?? const <CheckIn>[];

                return StreamBuilder<List<Task>>(
                  stream: _tasksStream,
                  initialData: const <Task>[],
                  builder: (context, tasksSnapshot) {
                    if (tasksSnapshot.hasError) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Error loading tasks', style: TextStyle(color: AppTheme.errorColor)),
                      );
                    }
                    final tasks = tasksSnapshot.data ?? const <Task>[];
                    return _buildSheetContent(checkIns, tasks);
                  },
                );
              },
            ),
          ),
        ),
      ),
    ),
    );
  }

  String? _cleanScheduledTime(String? raw) {
    if (raw == null) return null;
    final t = raw.trim();
    if (t.isEmpty || t.toLowerCase() == 'null') return null;
    return t;
  }

  List<String> get _effectiveSubTaskTemplates {
    if (widget.activity.subTaskTemplates.isNotEmpty) {
      return widget.activity.subTaskTemplates;
    }
    if (widget.activity.trackingType == 'single') {
      final time = _cleanScheduledTime(widget.activity.scheduledTime) ?? '';
      return [time.isEmpty ? widget.activity.name : '${widget.activity.name}|$time'];
    }
    return const [];
  }

  bool get _usesSubTaskTemplates =>
      widget.activity.trackingType == 'multiple' ||
      widget.activity.trackingType == 'single';

  Widget _buildSheetContent(List<CheckIn> checkIns, List<Task> tasks) {
    // Calculate today's completed check-ins
    final todayCheckIns = checkIns.where((c) => _isToday(c.timestamp) && c.checked).toList();
    final hasSkip = _isTargetDaySkipped(checkIns);
    
    final todayTask = _usesSubTaskTemplates
        ? tasks.firstWhere(
            (s) => _isToday(s.timestamp) && s.subTasks.isNotEmpty,
            orElse: () => Task(id: '', activityId: '', taskName: '', timestamp: DateTime.now(), checked: false),
          )
        : null;

    final todayCount = _usesSubTaskTemplates
        ? todayTask!.subTasks.where((s) => s.checked).length
        : todayCheckIns.length;

    final targetCount = _usesSubTaskTemplates
        ? (todayTask!.id.isNotEmpty ? todayTask.subTasks.length : _effectiveSubTaskTemplates.length)
        : widget.activity.targetCount;

    final isMultiple = targetCount > 1;
    final bool isCompleted = todayCount >= targetCount;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const VGapMd(),
        // Drawer drag handle
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: AppTheme.borderColor(context),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const VGapMd(),
        
        // Sheet Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (widget.activity.symbolValue != null &&
                            widget.activity.symbolValue!.isNotEmpty) ...[
                          HourLogLabelConfig.buildSymbol(
                            widget.activity.symbolValue!,
                            size: 22,
                            color: AppTheme.primaryColor,
                          ),
                          const HGapSm(),
                        ],
                        Expanded(
                          child: Text(
                            widget.activity.name,
                            style: AppTheme.headingMedium.copyWith(fontSize: 24),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const VGapXs(),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded, color: Colors.amber, size: 14),
                              const HGapXs(),
                              Text(
                                '+${widget.activity.points}',
                                style: const TextStyle(
                                  color: Color(0xFFB45309),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const HGapSm(),
                        Tooltip(
                          message: 'Activity Details',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ActivityDetailsScreen(
                                    activityId: widget.activity.id,
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppTheme.subtleFillColor(context),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.open_in_new_rounded,
                                size: 15,
                                color: AppTheme.textSecondaryColor(context),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: AppTheme.subtleFillColor(context),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close_rounded, color: AppTheme.textSecondaryColor(context), size: 20),
                ),
              ),
            ],
          ),
        ),
        const VGapMd(),
        Divider(color: AppTheme.borderColor(context), height: 1, indent: 24, endIndent: 24),
        const VGapSm(),

        Flexible(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              24,
              0,
              24,
              MediaQuery.paddingOf(context).bottom + 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
              // Streak & weekly progress card
              RepaintBoundary(
                child: ActivityStreakCard(
                  activity: widget.activity,
                  checkIns: checkIns,
                  tasks: tasks,
                  referenceDate: _targetDate,
                ),
              ),
              const VGapMd(),

              if (hasSkip) ...[
                _buildSkipBanner(),
                const VGapMd(),
              ],

              // 1. Current Check-In Section (only for legacy single activities without subTaskTemplates)
              if (widget.activity.trackingType == 'single' && !_usesSubTaskTemplates && !widget.subtasksReadOnly) ...[
                _buildCurrentCheckInCard(isCompleted, todayCount, targetCount, isMultiple, todayCheckIns, tasks, hasSkip),
                const VGapMd(),
              ],

              // Tasks checklist section (if activity has tasks enabled)
              if (_usesSubTaskTemplates) ...[
                _buildSubTasksSection(tasks, hasSkip, locked: widget.subtasksReadOnly),
                const VGapMd(),
              ],

              if (widget.activity.defaultDurationMinutes != null && todayCount > 0) ...[
                OutlinedButton.icon(
                  onPressed: () {
                    final now = DateTime.now();
                    final defaultMins = widget.activity.defaultDurationMinutes!;
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => LogHoursSheet(
                        initialLabel: widget.activity.name,
                        initialActivityId: widget.activity.id,
                        initialStartTime: now.subtract(Duration(minutes: defaultMins)),
                        initialEndTime: now,
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.primaryAccentColor(context),
                    side: BorderSide(color: AppTheme.borderColor(context)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.schedule_rounded, size: 18),
                  label: const Text(
                    'Log Hours',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const VGapMd(),
              ],

              if (widget.onSkip != null && !hasSkip) ...[
                _buildSkipButton(),
                const VGapSm(),
              ] else if (hasSkip && _isTargetToday) ...[
                _buildUndoSkipButton(checkIns),
                const VGapSm(),
              ],

              // Description section (shown below the action buttons if present)
              if (widget.activity.description != null && widget.activity.description!.isNotEmpty) ...[
                _buildDescriptionSection(widget.activity.description!),
                const VGapMd(),
              ],
              
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSkipBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.warningColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.warningColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.next_plan_rounded, color: AppTheme.warningColor, size: 18),
          const HGapSm(),
          Expanded(
            child: Text(
              _isTargetToday
                  ? 'Marked skipped for today'
                  : 'Marked skipped for this day - check-in locked',
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.warningColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUndoSkipButton(List<CheckIn> checkIns) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () => _undoSkip(checkIns),
        icon: const Icon(Icons.undo_rounded, size: 18),
        label: const Text('Undo skip'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.successColor,
          side: BorderSide(color: AppTheme.successColor.withValues(alpha: 0.4)),
          minimumSize: const Size(double.infinity, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  Widget _buildSkipButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: () {
          widget.onSkip!();
          Navigator.pop(context);
        },
        icon: const Icon(Icons.next_plan_rounded, size: 18),
        label: const Text('Skip for today'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.warningColor,
          side: BorderSide(color: AppTheme.warningColor.withValues(alpha: 0.4)),
          minimumSize: const Size(double.infinity, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      ),
    );
  }

  // CURRENT DATE & TIME CHECK-IN WIDGET
  Widget _buildCurrentCheckInCard(bool isCompleted, int todayCount, int targetCount, bool isMultiple, List<CheckIn> todayCheckIns, List<Task> tasks, bool hasSkip) {
    final canLog = _isLogAllowed(skipped: hasSkip);
    final formattedTime = todayCheckIns.isNotEmpty
        ? DateFormat('h:mm a').format(todayCheckIns.first.timestamp)
        : DateFormat('h:mm a').format(_now);

    final Widget card = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isCompleted
            ? AppTheme.primaryColor.withValues(alpha: 0.08)
            : AppTheme.surface(context).withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isCompleted
              ? AppTheme.primaryColor.withValues(alpha: 0.25)
              : AppTheme.borderColor(context),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Text Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  isMultiple ? 'Daily Progress' : 'Daily Habit Check-in',
                  style: TextStyle(
                    color: AppTheme.textPrimaryColor(context),
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
                const VGapXs(),
                Text(
                  isMultiple
                      ? '$todayCount of $targetCount logged ${_getDayLabel()}'
                      : (isCompleted ? 'Checked in ${_getDayLabel()} at $formattedTime' : 'Not checked in yet ${_getDayLabel()}'),
                  style: AppTheme.bodySmall.copyWith(
                    color: isCompleted ? AppTheme.successColor.withValues(alpha: 0.8) : AppTheme.textSecondaryColor(context),
                  ),
                ),
              ],
            ),
          ),
          const HGapMd(),
          
          // Action Checkbox/Button on the right
          GestureDetector(
            onTap: !canLog ? null : () => _handleTodayCheckIn(isCompleted, todayCheckIns, tasks, hasSkip),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: widget.activity.trackingType == 'single' ? BoxShape.rectangle : BoxShape.circle,
                borderRadius: widget.activity.trackingType == 'single' ? BorderRadius.circular(6) : null,
                color: isCompleted
                    ? AppTheme.primaryColor.withValues(alpha: !canLog ? 0.5 : 1.0)
                    : Colors.transparent,
                border: Border.all(
                  color: isCompleted
                      ? AppTheme.primaryColor.withValues(alpha: !canLog ? 0.5 : 1.0)
                      : AppTheme.textSecondaryColor(context).withValues(alpha: !canLog ? 0.25 : 0.5),
                  width: 2,
                ),
              ),
              child: widget.activity.trackingType == 'single'
                  ? (isCompleted
                      ? Icon(
                          Icons.check,
                          size: 14,
                          color: AppTheme.selectedChipTextColor(context)
                              .withValues(alpha: !canLog ? 0.5 : 1.0),
                        )
                      : null)
                  : Icon(
                      Icons.add,
                      size: 14,
                      color: (isCompleted
                              ? AppTheme.selectedChipTextColor(context)
                              : AppTheme.primaryAccentColor(context))
                          .withValues(alpha: !canLog ? 0.5 : 1.0),
                    ),
            ),
          ),
        ],
      ),
    );

    return _SwipeCoverPill(
      enabled: canLog,
      onTriggered: () => _handleTodayCheckIn(isCompleted, todayCheckIns, tasks, hasSkip),
      child: card,
    );
  }

  // ignore: unused_element
  Widget _buildProgressBar(int count, int target) {
    final double percent = (count / target).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${_getDayLabelCapitalized()}\'s Progress',
              style: AppTheme.bodySmall.copyWith(color: AppTheme.textSecondary, fontWeight: FontWeight.bold),
            ),
            Text(
              '${(percent * 100).toInt()}% completed',
              style: AppTheme.bodySmall.copyWith(
                color: percent >= 1.0 ? AppTheme.successColor : AppTheme.primaryLight,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const VGapXs(),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 8,
            width: double.infinity,
            color: AppTheme.subtleFillColor(context),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: percent,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: percent >= 1.0
                        ? [AppTheme.successColor, AppTheme.successColor.withValues(alpha: 0.7)]
                        : [AppTheme.primaryColor, AppTheme.primaryAccentColor(context)],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
  // HISTORY CHECKLIST LIST VIEW
  // ignore: unused_element
  Widget _buildHistorySection(List<CheckIn> checkIns, List<Task> tasks) {
    final List<_HistoryItem> historyItems = [];
    
    // Sort a copy of the checkIns list descending by timestamp
    final List<CheckIn> sortedCheckIns = List<CheckIn>.from(checkIns);
    sortedCheckIns.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    // Get the last 3 calendar days (Today, Yesterday, 2 Days Ago)
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final limitDate = today.subtract(const Duration(days: 2));

    // Add checked check-ins that fall within the last 3 calendar days
    for (var c in sortedCheckIns) {
      if (c.checked) {
        final date = DateTime(c.timestamp.year, c.timestamp.month, c.timestamp.day);
        if (!date.isBefore(limitDate)) {
          historyItems.add(_HistoryItem(
            id: c.id,
            timestamp: c.timestamp,
            checked: c.checked,
            subTaskName: c.subTaskName,
            isSubTask: c.subTaskName != null && c.subTaskName!.isNotEmpty,
            originalObject: c,
          ));
        }
      }
    }

    if (historyItems.isEmpty) {
      return _buildEmptyHistoryState();
    }

    // Sort descending by timestamp
    historyItems.sort((a, b) => b.timestamp.compareTo(a.timestamp));

    return _buildHistoryList(historyItems, tasks);
  }

  String _formatHistoryDate(DateTime timestamp) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final itemDate = DateTime(timestamp.year, timestamp.month, timestamp.day);

    final timeStr = DateFormat('h:mm a').format(timestamp);

    if (itemDate == today) {
      return 'Today • $timeStr';
    } else if (itemDate == yesterday) {
      return 'Yesterday • $timeStr';
    } else {
      final dayName = DateFormat('EEEE').format(timestamp);
      return '$dayName • $timeStr';
    }
  }

  Widget _buildHistoryList(List<_HistoryItem> items, List<Task> tasks) {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final formattedDate = _formatHistoryDate(item.timestamp);

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: AppTheme.surface(context).withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: item.checked ? AppTheme.primaryColor.withValues(alpha: 0.2) : AppTheme.borderColor(context),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 8,
                      color: item.checked ? AppTheme.primaryColor : AppTheme.textSecondaryColor(context).withValues(alpha: 0.5),
                    ),
                    const HGapMd(),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formattedDate,
                            style: AppTheme.bodyMedium.copyWith(
                              color: item.checked ? AppTheme.textPrimaryColor(context) : AppTheme.textSecondaryColor(context),
                              fontWeight: item.checked ? FontWeight.bold : FontWeight.normal,
                              fontSize: 13,
                            ),
                          ),
                          if (item.subTaskName != null) ...[
                            const VGapXs(),
                            Text(
                              item.subTaskName!.contains('|')
                                  ? (_usesSubTaskTemplates
                                      ? 'Task: ${item.subTaskName!.split('|').first} (${_formatTimeString(item.subTaskName!.split('|').last)})'
                                      : 'Task: ${item.subTaskName!.split('|').first}')
                                  : 'Task: ${item.subTaskName}',
                              style: TextStyle(
                                color: AppTheme.primaryLight,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const HGapMd(),
              // Delete Check-in
              if (_isToday(item.timestamp) && _isLogAllowed())
                GestureDetector(
                  onTap: () => _deleteHistoryItem(item, tasks),
                  child: const Icon(
                     Icons.delete_outline_rounded,
                    color: AppTheme.errorColor,
                    size: 20,
                  ),
                )
              else
                const SizedBox(width: 20),
            ],
          ),
        );
      },
    );
  }

  void _deleteHistoryItem(_HistoryItem item, List<Task> tasks) async {
    if (!_isLogAllowed()) return;
    if (!_isToday(item.timestamp)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cannot delete previous day\'s log entry.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    if (item.isSubTask) {
      try {
        await _checkInService.deleteCheckIn(item.id);
        
        if (_usesSubTaskTemplates) {
          // Find the corresponding container Task in loaded tasks
          final taskForDay = tasks.firstWhere(
            (s) => _isSameDay(s.timestamp, item.timestamp) && s.subTasks.isNotEmpty,
            orElse: () => Task(id: '', activityId: '', taskName: '', timestamp: item.timestamp, checked: false),
          );
          if (taskForDay.id.isNotEmpty) {
            final List<SubTask> updatedSubTasks = List<SubTask>.from(taskForDay.subTasks);
            final index = updatedSubTasks.indexWhere((st) {
              final cleanTitle = st.title.contains('|') ? st.title.split('|').first : st.title;
              return cleanTitle == item.subTaskName;
            });
            if (index != -1) {
              updatedSubTasks[index] = updatedSubTasks[index].copyWith(checked: false);
              
              final allChecked = updatedSubTasks.isNotEmpty && updatedSubTasks.every((st) => st.checked);
              final updatedTask = taskForDay.copyWith(subTasks: updatedSubTasks, checked: allChecked);
              await _activityService.updateTask(updatedTask);
            }
          }
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete history item: $e'), backgroundColor: AppTheme.errorColor),
        );
      }
    } else {
      _deleteCheckIn(item.id);
    }
  }

  Widget _buildEmptyHistoryState() {
    return Container(
      padding: const EdgeInsets.all(24),
      alignment: Alignment.center,
      child: Text(
        'No check-ins logged yet.',
        style: AppTheme.bodyMedium.copyWith(fontStyle: FontStyle.italic),
      ),
    );
  }

  Widget _buildDescriptionSection(String description) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const IconSm(Icons.description_rounded, color: AppTheme.textSecondary),
            const HGapSm(),
            Text(
              'Description'.toUpperCase(),
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.textSecondaryColor(context),
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
        const VGapSm(),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface(context).withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppTheme.borderColor(context),
              width: 1,
            ),
          ),
          child: ExpandableDescription(
            text: description,
            style: AppTheme.bodyMedium.copyWith(
              color: AppTheme.textPrimaryColor(context).withValues(alpha: 0.7),
            ),
          ),
        ),
      ],
    );
  }

  // ACTIONS
  void _handleTodayCheckIn(bool isCompleted, List<CheckIn> todayCheckIns, List<Task> tasks, bool hasSkip) async {
    if (!_isLogAllowed(skipped: hasSkip)) return;

    // For single check-ins, limit to 1 per day
    if (widget.activity.trackingType == 'single' && isCompleted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Already checked in ${_getDayLabel()}!'),
          backgroundColor: AppTheme.warningColor,
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    final checkInNow = DateTime(
      _targetDate.year,
      _targetDate.month,
      _targetDate.day,
      DateTime.now().hour,
      DateTime.now().minute,
      DateTime.now().second,
    );

    // For multiple activity sync subtasks logic
    if (_usesSubTaskTemplates) {
      final todayTask = tasks.firstWhere(
        (s) => _isToday(s.timestamp) && s.subTasks.isNotEmpty,
        orElse: () => Task(id: '', activityId: '', taskName: '', timestamp: checkInNow, checked: false),
      );

      if (todayTask.id.isEmpty) {
        // Create today's container and check all subtasks
        final List<SubTask> initialSubTasks = _effectiveSubTaskTemplates.map((template) {
          final parts = template.split('|');
          final title = parts.first;
          final timeStr = _cleanScheduledTime(parts.length > 1 ? parts.last : null);
          return SubTask(
            id: 'subtask-${DateTime.now().millisecondsSinceEpoch}-${template.hashCode}',
            title: title,
            checked: true,
            scheduledTime: timeStr,
          );
        }).toList();

        await _activityService.createTask(
          widget.activity.id,
          widget.activity.name,
          checkInNow,
          true,
          subTasks: initialSubTasks,
        );

        // Create check-in entries for each subtask
        for (var st in initialSubTasks) {
          await _checkInService.createCheckIn(
            widget.activity.id,
            checkInNow,
            true,
            subTaskName: st.title,
          );
        }
      } else {
        // Toggle all unchecked subtasks to checked
        final List<SubTask> updatedSubTasks = List<SubTask>.from(todayTask.subTasks);
        bool modified = false;
        for (int i = 0; i < updatedSubTasks.length; i++) {
          if (!updatedSubTasks[i].checked) {
            updatedSubTasks[i] = updatedSubTasks[i].copyWith(checked: true);
            modified = true;

            await _checkInService.createCheckIn(
              widget.activity.id,
              checkInNow,
              true,
              subTaskName: updatedSubTasks[i].title,
            );
          }
        }
        if (modified) {
          final updatedTask = todayTask.copyWith(subTasks: updatedSubTasks, checked: true);
          await _activityService.updateTask(updatedTask);
        }
      }
    }

    if (!mounted) return;
    AppToast.show(
      context: context,
      message: "Rewarded ${widget.activity.points} Stars!",
      backgroundColor: Colors.amber[800],
    );
  }

  void _deleteCheckIn(String id) async {
    try {
      await _checkInService.deleteCheckIn(id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete check-in: $e'), backgroundColor: AppTheme.errorColor),
      );
    }
  }

  // TASKS UI SECTION
  Widget _buildSubTasksSection(List<Task> tasks, bool hasSkip, {bool locked = false}) {
    final canLog = !locked && _isLogAllowed(skipped: hasSkip);
    final List<_SubTaskUiItem> uiItems = [];

    if (_usesSubTaskTemplates) {
      // Find today's container Task document
      final todayTask = tasks.firstWhere(
        (s) => _isToday(s.timestamp) && s.subTasks.isNotEmpty,
        orElse: () => Task(id: '', activityId: '', taskName: '', timestamp: DateTime.now(), checked: false),
      );

      if (todayTask.id.isEmpty) {
        // Container not created in Firestore yet: show templates as unchecked
        for (var template in _effectiveSubTaskTemplates) {
          final parts = template.split('|');
          final title = parts.first;
          final timeStr = _cleanScheduledTime(parts.length > 1 ? parts.last : null);
          uiItems.add(_SubTaskUiItem(
            name: title,
            checked: false,
            subTaskId: null,
            isTemplate: true,
            scheduledTime: timeStr,
          ));
        }
      } else {
        // Show subtasks from today's container Task
        for (var st in todayTask.subTasks) {
          final isTemplate = _effectiveSubTaskTemplates.any((t) => t.split('|').first == st.title);
          uiItems.add(_SubTaskUiItem(
            name: st.title,
            checked: st.checked,
            subTaskId: st.id,
            isTemplate: isTemplate,
            scheduledTime: _cleanScheduledTime(st.scheduledTime),
          ));
        }
      }
    }

    final displayItems = uiItems;
    final checkedCount = uiItems.where((i) => i.checked).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const IconSm(Icons.playlist_add_check_rounded, color: AppTheme.textSecondary),
            const HGapSm(),
            Text(
              'Tasks Checklist'.toUpperCase(),
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
        const VGapMd(),

        // List of sub-tasks
        if (displayItems.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Center(
              child: Text(
                'No tasks defined for this activity.',
                style: AppTheme.bodySmall.copyWith(fontStyle: FontStyle.italic),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Column(
              children: [
                ...displayItems.asMap().entries.map((entry) {
                  final index = entry.key;
                  final item = entry.value;
                  final isLast = index == displayItems.length - 1;

                  final Widget itemContainer = Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: item.checked 
                          ? AppTheme.primaryColor.withValues(alpha: 0.08) 
                          : AppTheme.surface(context).withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: item.checked 
                            ? AppTheme.primaryColor.withValues(alpha: 0.25) 
                            : AppTheme.borderColor(context),
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  item.name,
                                  style: TextStyle(
                                    color: item.checked ? AppTheme.textSecondaryColor(context) : AppTheme.textPrimaryColor(context),
                                    decoration: item.checked ? TextDecoration.lineThrough : null,
                                    fontSize: 14,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (_usesSubTaskTemplates && item.scheduledTime != null && item.scheduledTime!.isNotEmpty) ...[
                                const HGapSm(),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: item.checked
                                        ? AppTheme.subtleFillColor(context)
                                        : AppTheme.primaryColor.withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.access_time_rounded,
                                        size: 10,
                                        color: item.checked
                                            ? AppTheme.textSecondaryColor(context).withValues(alpha: 0.4)
                                            : AppTheme.primaryAccentColor(context),
                                      ),
                                      const HGapXs(),
                                      Text(
                                        _formatTimeString(item.scheduledTime!),
                                        style: TextStyle(
                                          color: item.checked
                                              ? AppTheme.textSecondaryColor(context).withValues(alpha: 0.4)
                                              : AppTheme.primaryAccentColor(context),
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
                        const HGapSm(),
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: !canLog ? null : () {
                            _toggleSubTask(item, tasks, hasSkip, locked: locked);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: item.checked
                                    ? AppTheme.primaryColor.withValues(alpha: !canLog ? 0.5 : 1.0)
                                    : Colors.transparent,
                                border: Border.all(
                                  color: item.checked
                                      ? AppTheme.primaryColor.withValues(alpha: !canLog ? 0.5 : 1.0)
                                      : AppTheme.textSecondaryColor(context).withValues(alpha: !canLog ? 0.25 : 0.5),
                                  width: 2,
                                ),
                              ),
                              child: item.checked
                                  ? Icon(
                                      Icons.check,
                                      size: 13,
                                      color: AppTheme.selectedChipTextColor(context)
                                          .withValues(alpha: !canLog ? 0.5 : 1.0),
                                    )
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );

                  return Padding(
                    padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
                    child: _SwipeCoverPill(
                      enabled: canLog,
                      onTriggered: () => _toggleSubTask(item, tasks, hasSkip, locked: locked),
                      child: itemContainer,
                    ),
                  );
                }),
                if (checkedCount > 0) ...[
                  const VGapSm(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Rewarded ${widget.activity.points * checkedCount} Stars',
                        style: TextStyle(
                          color: Colors.amber[400],
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.star_rounded, color: Colors.amber, size: 14),
                    ],
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  String _formatTimeForDisplay(TimeOfDay t) {
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final minute = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  String _formatTimeString(String time24h) {
    try {
      final parts = time24h.split(':');
      if (parts.length != 2) return time24h;
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final time = TimeOfDay(hour: hour, minute: minute);
      return _formatTimeForDisplay(time);
    } catch (_) {
      return time24h;
    }
  }

  void _toggleSubTask(_SubTaskUiItem item, List<Task> tasks, bool hasSkip, {bool locked = false}) async {
    if (locked || !_isLogAllowed(skipped: hasSkip)) return;

    final newChecked = !item.checked;
    if (newChecked) {
      PartyCelebrationOverlay.show(context);
    }
    final checkInNow = DateTime(
      _targetDate.year,
      _targetDate.month,
      _targetDate.day,
      DateTime.now().hour,
      DateTime.now().minute,
      DateTime.now().second,
    );

    if (_usesSubTaskTemplates) {
      // Find today's container Task
      final todayTask = tasks.firstWhere(
        (s) => _isToday(s.timestamp) && s.subTasks.isNotEmpty,
        orElse: () => Task(id: '', activityId: '', taskName: '', timestamp: checkInNow, checked: false),
      );

      try {
        if (todayTask.id.isEmpty) {
          // Create a new Task container for today with all templates
          final List<SubTask> initialSubTasks = _effectiveSubTaskTemplates.map((template) {
            final parts = template.split('|');
            final title = parts.first;
            final timeStr = _cleanScheduledTime(parts.length > 1 ? parts.last : null);
            final isToggled = title == item.name && timeStr == item.scheduledTime;

            return SubTask(
              id: 'subtask-${DateTime.now().millisecondsSinceEpoch}-${template.hashCode}',
              title: title,
              checked: isToggled,
              scheduledTime: timeStr,
            );
          }).toList();

          final allChecked = initialSubTasks.every((st) => st.checked);

          await _activityService.createTask(
            widget.activity.id,
            widget.activity.name,
            checkInNow,
            allChecked,
            subTasks: initialSubTasks,
          );

          if (newChecked) {
            await _checkInService.createCheckIn(
              widget.activity.id,
              checkInNow,
              true,
              subTaskName: item.name,
            );
            if (!mounted) return;
            AppToast.show(
              context: context,
              message: "Rewarded ${widget.activity.points} Stars!",
              backgroundColor: Colors.amber[800],
            );
          }
        } else {
          // Toggle the subtask inside the existing container
          final List<SubTask> updatedSubTasks = List<SubTask>.from(todayTask.subTasks);
          final index = updatedSubTasks.indexWhere((st) {
            if (item.subTaskId != null) {
              return st.id == item.subTaskId;
            } else {
              return st.title == item.name && st.scheduledTime == item.scheduledTime;
            }
          });

          if (index != -1) {
            updatedSubTasks[index] = updatedSubTasks[index].copyWith(checked: newChecked);
            
            final allChecked = updatedSubTasks.isNotEmpty && updatedSubTasks.every((st) => st.checked);
            final updatedTask = todayTask.copyWith(subTasks: updatedSubTasks, checked: allChecked);
            await _activityService.updateTask(updatedTask);

            // Create or delete check-in log entry
            if (newChecked) {
              await _checkInService.createCheckIn(
                widget.activity.id,
                checkInNow,
                true,
                subTaskName: item.name,
              );
              if (!mounted) return;
              AppToast.show(
                context: context,
                message: "Rewarded ${widget.activity.points} Stars!",
                backgroundColor: Colors.amber[800],
              );
            } else {
              final existing = await _checkInService.getCheckInsForActivity(widget.activity.id);
              final todayCheckIn = existing.firstWhere(
                (c) => _isToday(c.timestamp) && c.subTaskName == item.name && c.checked,
                orElse: () => CheckIn(id: '', activityId: '', timestamp: checkInNow, checked: false),
              );
              if (todayCheckIn.id.isNotEmpty) {
                await _checkInService.deleteCheckIn(todayCheckIn.id);
              }
            }
          }
        }
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to toggle sub-task: $e'), backgroundColor: AppTheme.errorColor),
        );
      }
    }
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.day == b.day && a.month == b.month && a.year == b.year;
  }
}

class _SubTaskUiItem {
  final String name;
  final bool checked;
  final String? subTaskId;
  final bool isTemplate;
  final String? scheduledTime;

  _SubTaskUiItem({
    required this.name,
    required this.checked,
    this.subTaskId,
    required this.isTemplate,
    this.scheduledTime,
  });
}

class _HistoryItem {
  final String id;
  final DateTime timestamp;
  final bool checked;
  final String? subTaskName;
  final bool isSubTask;
  final dynamic originalObject;

  _HistoryItem({
    required this.id,
    required this.timestamp,
    required this.checked,
    this.subTaskName,
    required this.isSubTask,
    required this.originalObject,
  });
}

class _SwipeCoverPill extends StatefulWidget {
  final Widget child;
  final bool enabled;
  final VoidCallback onTriggered;

  const _SwipeCoverPill({
    required this.child,
    required this.enabled,
    required this.onTriggered,
  });

  @override
  State<_SwipeCoverPill> createState() => _SwipeCoverPillState();
}

class _SwipeCoverPillState extends State<_SwipeCoverPill> {
  double _dragOffset = 0.0;

  void _finishDrag(double width) {
    final progress = (_dragOffset.abs() / width).clamp(0.0, 1.0);
    if (progress >= 0.45) {
      widget.onTriggered();
    }
    setState(() {
      _dragOffset = 0.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > 0 ? constraints.maxWidth : 300.0;
        final progress = (_dragOffset.abs() / width).clamp(0.0, 1.0);
        final fromLeft = _dragOffset >= 0;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: widget.enabled
              ? (details) {
                  setState(() {
                    _dragOffset = (_dragOffset + details.delta.dx * 1.6).clamp(-width, width);
                  });
                }
              : null,
          onHorizontalDragEnd: widget.enabled ? (_) => _finishDrag(width) : null,
          onHorizontalDragCancel: widget.enabled ? () => _finishDrag(width) : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                widget.child,
                if (_dragOffset != 0.0)
                  Positioned.fill(
                    child: Align(
                      alignment: fromLeft ? Alignment.centerLeft : Alignment.centerRight,
                      child: Container(
                        width: width * progress,
                        color: AppTheme.successColor.withValues(alpha: 0.28),
                        alignment: fromLeft ? Alignment.centerLeft : Alignment.centerRight,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: progress > 0.12
                            ? const Icon(
                                Icons.check_rounded,
                                color: AppTheme.successColor,
                                size: 20,
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}


