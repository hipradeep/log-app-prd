import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:log/core/core_services.dart' hide Activity, CheckIn;
import '../models/activity.dart';
import '../models/check_in.dart';
import '../services/activity_service.dart';
import '../services/check_in_service.dart';
import '../services/service_locator.dart';
import '../theme/app_theme.dart';
import '../widgets/app_spacers.dart';
import '../widgets/full_screen_page.dart';
import '../widgets/app_bar_icon_button.dart';
import 'manage_labels_screen.dart';

class ActivityGridScreen extends StatefulWidget {
  const ActivityGridScreen({super.key});

  @override
  State<ActivityGridScreen> createState() => _ActivityGridScreenState();
}

class _ActivityGridScreenState extends State<ActivityGridScreen> {
  static const double _leftColWidthRatio = 0.35;
  static const double _leftColMaxWidth = 135.0;
  static const double _collapsedLeftColWidth = 44.0;
  static const double _headerHeight = 46.0;
  static const double _rowHeight = 44.0;
  static final DateFormat _monthYearFormat = DateFormat('MMMM yyyy');
  static final DateFormat _todayDateFormat = DateFormat('EEE, d MMM yyyy');
  static final DateFormat _weekdayInitialFormat = DateFormat('E');

  late final ScrollController _horizontalController;
  late final Stream<List<Activity>> _activitiesStream;
  late final DateTime _now;
  late final DateTime _today;
  late int _selectedYear;
  late int _selectedMonth;
  late int _daysInMonth;
  late Stream<List<CheckIn>> _monthCheckInsStream;
  bool _didInitialScroll = false;
  bool _isLeftColumnCollapsed = false;
  bool _isTransitionComplete = false;
  Animation<double>? _routeAnimation;
  double? _lastDayColWidth;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isTransitionComplete) return;
    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || animation.status == AnimationStatus.completed) {
      _isTransitionComplete = true;
    } else if (_routeAnimation != animation) {
      _routeAnimation?.removeStatusListener(_onRouteAnimationStatus);
      _routeAnimation = animation;
      animation.addStatusListener(_onRouteAnimationStatus);
    }
  }

  void _onRouteAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) {
      setState(() {
        _isTransitionComplete = true;
      });
    }
  }

  void _toggleLeftColumn() {
    final double? oldColWidth = _lastDayColWidth;
    final double oldOffset =
        _horizontalController.hasClients ? _horizontalController.offset : 0.0;
    setState(() {
      _isLeftColumnCollapsed = !_isLeftColumnCollapsed;
    });
    if (oldColWidth != null && oldColWidth > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final double? newColWidth = _lastDayColWidth;
        if (newColWidth != null && _horizontalController.hasClients) {
          final double dayIndex = oldOffset / oldColWidth;
          final double maxScroll = _horizontalController.position.maxScrollExtent;
          final double target = (dayIndex * newColWidth).clamp(0.0, maxScroll);
          _horizontalController.jumpTo(target);
        }
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    _today = DateTime(_now.year, _now.month, _now.day);
    _selectedYear = _now.year;
    _selectedMonth = _now.month;
    _daysInMonth = DateTime(_selectedYear, _selectedMonth + 1, 0).day;

    _horizontalController = ScrollController();

    _activitiesStream = getIt<ActivityService>().getActivitiesStream();
    _updateMonthStream();
  }

  void _updateMonthStream() {
    _monthCheckInsStream = getIt<CheckInService>().getCheckInsStreamForRange(
      DateTime(_selectedYear, _selectedMonth, 1),
      DateTime(_selectedYear, _selectedMonth + 1, 1),
    );
  }

  Future<void> _pickMonth() async {
    int tempYear = _selectedYear;
    const monthNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];

    final picked = await showDialog<(int, int)>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppTheme.surface(context),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () => setDialogState(() => tempYear--),
                  ),
                  Text(
                    '$tempYear',
                    style: TextStyle(
                      color: AppTheme.textPrimaryColor(context),
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: tempYear < _today.year
                        ? () => setDialogState(() => tempYear++)
                        : null,
                  ),
                ],
              ),
              content: SizedBox(
                width: 260,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: List.generate(12, (index) {
                    final month = index + 1;
                    final isFutureMonth =
                        tempYear > _today.year || (tempYear == _today.year && month > _today.month);
                    final isSelected = tempYear == _selectedYear && month == _selectedMonth;

                    return ChoiceChip(
                      label: Text(monthNames[index]),
                      selected: isSelected,
                      onSelected: isFutureMonth
                          ? null
                          : (_) => Navigator.pop(dialogContext, (tempYear, month)),
                      selectedColor: AppTheme.primaryColor.withValues(alpha: 0.2),
                      backgroundColor: AppTheme.background(context).withValues(alpha: 0.4),
                      labelStyle: TextStyle(
                        color: isFutureMonth
                            ? AppTheme.textSecondaryColor(context).withValues(alpha: 0.4)
                            : (isSelected
                                ? AppTheme.primaryColor
                                : AppTheme.textPrimaryColor(context)),
                        fontSize: 12,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    );
                  }),
                ),
              ),
            );
          },
        );
      },
    );

    if (picked != null && (picked.$1 != _selectedYear || picked.$2 != _selectedMonth)) {
      setState(() {
        _selectedYear = picked.$1;
        _selectedMonth = picked.$2;
        _daysInMonth = DateTime(_selectedYear, _selectedMonth + 1, 0).day;
        _didInitialScroll = false;
        _updateMonthStream();
      });
    }
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_onRouteAnimationStatus);
    _horizontalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedMonthDate = DateTime(_selectedYear, _selectedMonth, 1);
    return FullScreenPage(
      title: 'Activity Grid',
      showBackButton: true,
      isScrollable: false,
      padding: EdgeInsets.zero,
      actions: [
        AppBarIconButton(
          icon: Icons.calendar_month_rounded,
          tooltip: 'Select Month',
          onTap: _pickMonth,
        ),
      ],
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _monthYearFormat.format(selectedMonthDate).toUpperCase(),
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.primaryAccentColor(context),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              Text(
                _todayDateFormat.format(_today),
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: !_isTransitionComplete
              ? Center(
                  child: CircularProgressIndicator(color: AppTheme.primaryColor),
                )
              : StreamBuilder<List<Activity>>(
            stream: _activitiesStream,
            builder: (context, actSnap) {
              if (actSnap.connectionState == ConnectionState.waiting && !actSnap.hasData) {
                return Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
              }
              final allActivities = actSnap.data ?? const <Activity>[];

              return StreamBuilder<List<CheckIn>>(
                stream: _monthCheckInsStream,
                builder: (context, checkInSnap) {
                  final checkIns = checkInSnap.data ?? const <CheckIn>[];
                  final checkInActivityIds = checkIns.map((c) => c.activityId).toSet();
                  final monthStart = DateTime(_selectedYear, _selectedMonth, 1);
                  final monthEnd = DateTime(_selectedYear, _selectedMonth, _daysInMonth);
                  final activities = allActivities.where((a) {
                    if (checkInActivityIds.contains(a.id)) return true;
                    if (!a.isActive) {
                      if (a.pausedAt == null) return false;
                      final pausedDay = DateTime(
                        a.pausedAt!.year,
                        a.pausedAt!.month,
                        a.pausedAt!.day,
                      );
                      if (pausedDay.isBefore(monthStart)) return false;
                    }
                    final rawStart = a.startDate ?? a.timestamp;
                    final startDay = DateTime(rawStart.year, rawStart.month, rawStart.day);
                    if (startDay.isAfter(monthEnd)) return false;
                    if (a.endDate != null) {
                      final endDay = DateTime(
                        a.endDate!.year,
                        a.endDate!.month,
                        a.endDate!.day,
                      );
                      if (endDay.isBefore(monthStart)) return false;
                    }
                    return true;
                  }).toList();

                  if (activities.isEmpty) {
                    return Center(
                      child: Text(
                        'No activities for this month.',
                        style: AppTheme.bodyMedium.copyWith(
                          color: AppTheme.textSecondaryColor(context),
                        ),
                      ),
                    );
                  }
                  final Map<String, CheckIn> checkInLookup = {};
                  final Map<String, Set<String>> multiCheckedKeys = {};
                  for (final c in checkIns) {
                    final key = '${c.activityId}_${c.timestamp.year}_${c.timestamp.month}_${c.timestamp.day}';
                    final prev = checkInLookup[key];
                    if (prev == null || (!prev.checked && c.checked)) {
                      checkInLookup[key] = c;
                    }
                    if (c.checked) {
                      multiCheckedKeys.putIfAbsent(key, () => <String>{}).add(
                        c.subTaskName ?? c.id,
                      );
                    }
                  }
                  final Map<String, int> checkInCountLookup = {
                    for (final entry in multiCheckedKeys.entries) entry.key: entry.value.length,
                  };

                  final List<_ActivityStat> activityStats = activities.map((activity) {
                    final target = activity.targetCount > 0 ? activity.targetCount : 1;
                    int completedDays = 0;
                    double score = 0;
                    for (int day = 1; day <= _daysInMonth; day++) {
                      final key = '${activity.id}_${_selectedYear}_${_selectedMonth}_$day';
                      final checkIn = checkInLookup[key];
                      final isSkipped = checkIn?.skipped == true;
                      if (isSkipped) continue;
                      if (activity.trackingType == 'multiple') {
                        final count = checkInCountLookup[key] ?? 0;
                        if (count >= target) {
                          completedDays++;
                        }
                        score += (count / target).clamp(0.0, 1.0);
                      } else if (checkIn != null && checkIn.checked) {
                        completedDays++;
                        score += 1.0;
                      }
                    }
                    return _ActivityStat(
                      activity: activity,
                      completedDays: completedDays,
                      score: score,
                    );
                  }).toList()
                    ..sort((a, b) {
                      final byDays = b.completedDays.compareTo(a.completedDays);
                      if (byDays != 0) return byDays;
                      final byScore = b.score.compareTo(a.score);
                      if (byScore != 0) return byScore;
                      return a.activity.name.compareTo(b.activity.name);
                    });
                  final topActivities = activityStats.take(3).toList();

                  return SingleChildScrollView(
                    padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LayoutBuilder(
                          builder: (context, rowConstraints) {
                            final leftColWidth = _isLeftColumnCollapsed
                                ? _collapsedLeftColWidth
                                : math.min(
                                    rowConstraints.maxWidth * _leftColWidthRatio,
                                    _leftColMaxWidth,
                                  );
                            final gridMaxWidth = rowConstraints.maxWidth - leftColWidth;
                            final dayColWidth = (gridMaxWidth / 7).clamp(32.0, 56.0);
                            _lastDayColWidth = dayColWidth;
                            if (!_didInitialScroll) {
                              _didInitialScroll = true;
                              final isCurrentMonth =
                                  _selectedYear == _today.year && _selectedMonth == _today.month;
                              final initialDayIndex = isCurrentMonth
                                  ? (_today.day - 1 - 5).clamp(0, _daysInMonth - 1)
                                  : 0;
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (_horizontalController.hasClients) {
                                  final maxScroll = _horizontalController.position.maxScrollExtent;
                                  final target = (initialDayIndex * dayColWidth).clamp(0.0, maxScroll);
                                  _horizontalController.jumpTo(target);
                                }
                              });
                            }
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Percentage-based left activity column (35% of width, max 135px, or 44px when collapsed)
                                _LeftActivityColumn(
                                  activities: activities,
                                  colWidth: leftColWidth,
                                  headerHeight: _headerHeight,
                                  rowHeight: _rowHeight,
                                  isCollapsed: _isLeftColumnCollapsed,
                                  onToggleCollapse: _toggleLeftColumn,
                                ),
                                // Horizontally scrollable days grid (7 visible columns: 5 past + today + 1 future by default)
                                Expanded(
                                  child: RepaintBoundary(
                                    child: SingleChildScrollView(
                                      controller: _horizontalController,
                                      scrollDirection: Axis.horizontal,
                                      child: _DaysGrid(
                                      activities: activities,
                                      year: _selectedYear,
                                      month: _selectedMonth,
                                      daysInMonth: _daysInMonth,
                                      today: _today,
                                      colWidth: dayColWidth,
                                      headerHeight: _headerHeight,
                                      rowHeight: _rowHeight,
                                      checkInLookup: checkInLookup,
                                      checkInCountLookup: checkInCountLookup,
                                      weekdayFormat: _weekdayInitialFormat,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            );
                          },
                        ),
                        const VGapLg(),
                        _BestActivitiesSection(
                          topActivities: topActivities,
                          daysInMonth: _daysInMonth,
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _LeftActivityColumn extends StatelessWidget {
  final List<Activity> activities;
  final double colWidth;
  final double headerHeight;
  final double rowHeight;
  final bool isCollapsed;
  final VoidCallback onToggleCollapse;

  const _LeftActivityColumn({
    required this.activities,
    required this.colWidth,
    required this.headerHeight,
    required this.rowHeight,
    required this.isCollapsed,
    required this.onToggleCollapse,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.borderColor(context);
    return SizedBox(
      width: colWidth,
      child: Column(
        children: [
          GestureDetector(
            onTap: onToggleCollapse,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: headerHeight,
              alignment: isCollapsed ? Alignment.center : Alignment.centerLeft,
              padding: EdgeInsets.symmetric(horizontal: isCollapsed ? 4 : 10),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
                border: Border(
                  top: BorderSide(color: borderColor),
                  bottom: BorderSide(color: borderColor),
                  right: BorderSide(color: borderColor),
                ),
              ),
              child: isCollapsed
                  ? _SidebarCollapseIcon(
                      color: AppTheme.primaryColor,
                      isCollapsed: true,
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: Text(
                            'ACTIVITY',
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bodySmall.copyWith(
                              color: AppTheme.primaryColor,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.0,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        _SidebarCollapseIcon(
                          color: AppTheme.primaryColor,
                          isCollapsed: false,
                        ),
                      ],
                    ),
            ),
          ),
          ...activities.map((activity) {
            final hasSymbol =
                activity.symbolValue != null && activity.symbolValue!.isNotEmpty;
            final Widget iconWidget = hasSymbol
                ? HourLogLabelConfig.buildSymbol(
                    activity.symbolValue!,
                    size: isCollapsed ? 16 : 13,
                    color: AppTheme.primaryAccentColor(context),
                  )
                : Icon(
                    activity.hasSubTasks
                        ? Icons.checklist_rounded
                        : Icons.check_circle_outline_rounded,
                    size: isCollapsed ? 17 : 14,
                    color: AppTheme.primaryAccentColor(context),
                  );

            return Container(
              height: rowHeight,
              alignment: isCollapsed ? Alignment.center : Alignment.centerLeft,
              padding: EdgeInsets.symmetric(horizontal: isCollapsed ? 4 : 10),
              decoration: BoxDecoration(
                color: AppTheme.surface(context).withValues(alpha: 0.4),
                border: Border(
                  bottom: BorderSide(color: borderColor),
                  right: BorderSide(color: borderColor),
                ),
              ),
              child: isCollapsed
                  ? Tooltip(message: activity.name, child: iconWidget)
                  : Row(
                      children: [
                        iconWidget,
                        const HGapXs(),
                        Expanded(
                          child: Text(
                            activity.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppTheme.textPrimaryColor(context),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
            );
          }),
        ],
      ),
    );
  }
}

class _SidebarCollapseIcon extends StatelessWidget {
  final Color color;
  final bool isCollapsed;

  const _SidebarCollapseIcon({
    required this.color,
    required this.isCollapsed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 17,
      height: 14,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3.5),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            width: 4.5,
            color: isCollapsed ? color.withValues(alpha: 0.25) : null,
          ),
          Container(width: 1.5, color: color),
        ],
      ),
    );
  }
}

class _DaysGrid extends StatelessWidget {
  final List<Activity> activities;
  final int year;
  final int month;
  final int daysInMonth;
  final DateTime today;
  final double colWidth;
  final double headerHeight;
  final double rowHeight;
  final Map<String, CheckIn> checkInLookup;
  final Map<String, int> checkInCountLookup;
  final DateFormat weekdayFormat;

  const _DaysGrid({
    required this.activities,
    required this.year,
    required this.month,
    required this.daysInMonth,
    required this.today,
    required this.colWidth,
    required this.headerHeight,
    required this.rowHeight,
    required this.checkInLookup,
    required this.checkInCountLookup,
    required this.weekdayFormat,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.borderColor(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Day numbers header row
        Row(
          children: List.generate(daysInMonth, (index) {
            final day = index + 1;
            final date = DateTime(year, month, day);
            final isToday = date == today;
            final weekdayLabel = weekdayFormat.format(date).substring(0, 1);

            return Container(
              width: colWidth,
              height: headerHeight,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isToday
                    ? AppTheme.primaryColor.withValues(alpha: 0.18)
                    : AppTheme.surface(context).withValues(alpha: 0.5),
                border: Border(
                  top: BorderSide(color: borderColor),
                  bottom: BorderSide(color: borderColor),
                  right: BorderSide(color: borderColor),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$day',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: isToday ? FontWeight.bold : FontWeight.w600,
                      color: isToday
                          ? AppTheme.primaryColor
                          : AppTheme.textPrimaryColor(context),
                    ),
                  ),
                  Text(
                    weekdayLabel,
                    style: TextStyle(
                      fontSize: 9,
                      color: isToday
                          ? AppTheme.primaryColor
                          : AppTheme.textSecondaryColor(context),
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
        // Activity rows
        ...activities.map((activity) {
          return Row(
            children: List.generate(daysInMonth, (index) {
              final day = index + 1;
              final date = DateTime(year, month, day);
              final isToday = date == today;
              final isFuture = date.isAfter(today);
              final key = '${activity.id}_${year}_${month}_$day';
              final checkIn = checkInLookup[key];
              final isChecked = checkIn?.checked == true;
              final isSkipped = checkIn?.skipped == true;
              final target = activity.targetCount > 0 ? activity.targetCount : 1;
              final completedCount = activity.trackingType == 'multiple'
                  ? (checkInCountLookup[key] ?? 0)
                  : (isChecked ? 1 : 0);

              return Container(
                  width: colWidth,
                  height: rowHeight,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isToday
                        ? AppTheme.primaryColor.withValues(alpha: 0.06)
                        : Colors.transparent,
                    border: Border(
                      bottom: BorderSide(color: borderColor),
                      right: BorderSide(color: borderColor),
                    ),
                  ),
                  child: isFuture
                      ? const SizedBox.shrink()
                      : _CircularFillCell(
                          completedCount: completedCount,
                          totalCount: target,
                          isSkipped: isSkipped,
                        ),
                );
            }),
          );
        }),
      ],
    );
  }
}

class _CircularFillCell extends StatelessWidget {
  final int completedCount;
  final int totalCount;
  final bool isSkipped;

  const _CircularFillCell({
    required this.completedCount,
    required this.totalCount,
    required this.isSkipped,
  });

  @override
  Widget build(BuildContext context) {
    final safeTotal = totalCount > 0 ? totalCount : 1;
    final clampedCompleted = completedCount.clamp(0, safeTotal);
    final isFull = clampedCompleted >= safeTotal;

    return RepaintBoundary(
      child: SizedBox(
        width: 20,
        height: 20,
        child: CustomPaint(
          painter: _CircularFillPainter(
            progress: clampedCompleted / safeTotal,
            filledColor: isSkipped && clampedCompleted == 0
                ? AppTheme.warningColor
                : AppTheme.primaryColor,
            emptyColor: AppTheme.textSecondaryColor(context).withValues(alpha: 0.12),
            borderColor: isSkipped && clampedCompleted == 0
                ? AppTheme.warningColor
                : AppTheme.textSecondaryColor(context).withValues(alpha: 0.4),
          ),
          child: isFull
              ? Icon(
                  Icons.check_rounded,
                  size: 13,
                  color: AppTheme.selectedChipTextColor(context),
                )
              : (isSkipped && clampedCompleted == 0
                  ? const Icon(
                      Icons.remove_rounded,
                      size: 12,
                      color: AppTheme.warningColor,
                    )
                  : null),
        ),
      ),
    );
  }
}

class _CircularFillPainter extends CustomPainter {
  final double progress;
  final Color filledColor;
  final Color emptyColor;
  final Color borderColor;

  const _CircularFillPainter({
    required this.progress,
    required this.filledColor,
    required this.emptyColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final bgPaint = Paint()..color = emptyColor;
    canvas.drawCircle(center, radius, bgPaint);

    if (progress > 0) {
      final fillPaint = Paint()..color = filledColor;
      final sweep = (2 * math.pi) * progress;
      canvas.drawArc(rect, -math.pi / 2, sweep, true, fillPaint);
    }

    final borderPaint = Paint()
      ..color = progress > 0 ? filledColor : borderColor
      ..strokeWidth = 1.3
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, radius - 0.65, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _CircularFillPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.filledColor != filledColor ||
        oldDelegate.emptyColor != emptyColor;
  }
}

class _ActivityStat {
  final Activity activity;
  final int completedDays;
  final double score;

  const _ActivityStat({
    required this.activity,
    required this.completedDays,
    required this.score,
  });
}

class _BestActivitiesSection extends StatelessWidget {
  final List<_ActivityStat> topActivities;
  final int daysInMonth;

  const _BestActivitiesSection({
    required this.topActivities,
    required this.daysInMonth,
  });

  @override
  Widget build(BuildContext context) {
    if (topActivities.isEmpty) return const SizedBox.shrink();
    final borderColor = AppTheme.borderColor(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'BEST ACTIVITIES (TOP 3)',
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.textSecondaryColor(context),
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
              fontSize: 11,
            ),
          ),
          const VGapSm(),
          ...List.generate(topActivities.length, (index) {
            final item = topActivities[index];
            final rank = index + 1;
            final isLast = index == topActivities.length - 1;
            final Color badgeColor = switch (rank) {
              1 => const Color(0xFFF59E0B),
              2 => const Color(0xFF94A3B8),
              _ => const Color(0xFFCD7F32),
            };

            return Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                border: isLast
                    ? null
                    : Border(bottom: BorderSide(color: borderColor.withValues(alpha: 0.5))),
              ),
              child: Row(
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '$rank',
                      style: TextStyle(
                        color: badgeColor,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const HGapMd(),
                  Expanded(
                    child: Text(
                      item.activity.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.textPrimaryColor(context),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const HGapSm(),
                  Text(
                    '${item.completedDays}/$daysInMonth days',
                    style: TextStyle(
                      color: item.completedDays > 0
                          ? AppTheme.primaryColor
                          : AppTheme.textSecondaryColor(context),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
