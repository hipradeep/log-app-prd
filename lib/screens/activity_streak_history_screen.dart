import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/activity.dart';
import '../models/check_in.dart';
import '../models/task.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_streak_card.dart';
import '../widgets/app_spacers.dart';
import '../widgets/full_screen_page.dart';

class ActivityStreakHistoryScreen extends StatefulWidget {
  final Activity activity;
  final List<CheckIn> checkIns;
  final List<Task> tasks;

  const ActivityStreakHistoryScreen({
    super.key,
    required this.activity,
    required this.checkIns,
    required this.tasks,
  });

  @override
  State<ActivityStreakHistoryScreen> createState() =>
      _ActivityStreakHistoryScreenState();
}

class _ActivityStreakHistoryScreenState
    extends State<ActivityStreakHistoryScreen> {
  static final DateFormat _monthLabelFormat = DateFormat('MMMM yyyy');

  late final DateTime _today;
  late final Map<int, double> _dailyProgress;
  late final Set<int> _skippedDays;
  late final DateTime _minStartMonth;
  late final int _minYear;
  late final int _maxYear;
  late int _selectedYear;
  late List<DateTime> _monthsForSelectedYear;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _today = DateTime(now.year, now.month, now.day);
    _dailyProgress = ActivityStreakCard.buildDailyProgressMap(
      widget.activity,
      widget.checkIns,
      widget.tasks,
    );
    _skippedDays = ActivityStreakCard.buildSkippedDaysSet(widget.checkIns);

    DateTime earliest = widget.activity.startDate ?? _today;
    for (final c in widget.checkIns) {
      if (c.timestamp.isBefore(earliest)) earliest = c.timestamp;
    }
    for (final t in widget.tasks) {
      if (t.timestamp.isBefore(earliest)) earliest = t.timestamp;
    }

    final endRef = widget.activity.pausedAt ?? _today;
    _minStartMonth = DateTime(earliest.year, earliest.month, 1);
    _minYear = _minStartMonth.year <= endRef.year ? _minStartMonth.year : endRef.year;
    _maxYear = _today.year;
    _selectedYear = endRef.year.clamp(_minYear, _maxYear);
    _monthsForSelectedYear = _computeMonthsForYear(_selectedYear);
  }

  List<DateTime> _computeMonthsForYear(int year) {
    final int firstMonth = year == _minStartMonth.year ? _minStartMonth.month : 1;
    final int lastMonth = year == _today.year ? _today.month : 12;
    return [
      for (int m = lastMonth; m >= firstMonth; m--) DateTime(year, m, 1),
    ];
  }

  void _selectYear(int year) {
    if (year == _selectedYear || year < _minYear || year > _maxYear) return;
    setState(() {
      _selectedYear = year;
      _monthsForSelectedYear = _computeMonthsForYear(_selectedYear);
    });
  }

  @override
  Widget build(BuildContext context) {
    final years = [
      for (int y = _maxYear; y >= _minYear; y--) y,
    ];

    return FullScreenPage(
      title: widget.activity.name,
      showBackButton: true,
      isScrollable: false,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      actions: [
        PopupMenuButton<int>(
          initialValue: _selectedYear,
          onSelected: _selectYear,
          color: AppTheme.surface(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: AppTheme.borderColor(context)),
          ),
          itemBuilder: (context) => years
              .map(
                (y) => PopupMenuItem<int>(
                  value: y,
                  child: Text(
                    '$y',
                    style: TextStyle(
                      color: y == _selectedYear
                          ? AppTheme.primaryColor
                          : AppTheme.textPrimaryColor(context),
                      fontWeight:
                          y == _selectedYear ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              )
              .toList(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.subtleFillColor(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderColor(context)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$_selectedYear',
                  style: TextStyle(
                    color: AppTheme.textPrimaryColor(context),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const HGapXs(),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 16,
                  color: AppTheme.textSecondaryColor(context),
                ),
              ],
            ),
          ),
        ),
      ],
      children: [
        Expanded(
          child: ListView.separated(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.only(
              top: 4,
              bottom: MediaQuery.paddingOf(context).bottom + 24,
            ),
            itemCount: _monthsForSelectedYear.length,
            separatorBuilder: (_, _) => const VGapMd(),
            itemBuilder: (context, index) {
              final monthDate = _monthsForSelectedYear[index];
              return ActivityMonthCalendarCard(
                key: ValueKey('${monthDate.year}_${monthDate.month}'),
                monthDate: monthDate,
                monthLabel: _monthLabelFormat.format(monthDate),
                today: _today,
                dailyProgress: _dailyProgress,
                skippedDays: _skippedDays,
              );
            },
          ),
        ),
      ],
    );
  }
}

class ActivityMonthCalendarCard extends StatelessWidget {
  final DateTime monthDate;
  final String monthLabel;
  final DateTime today;
  final Map<int, double> dailyProgress;
  final Set<int> skippedDays;

  const ActivityMonthCalendarCard({
    super.key,
    required this.monthDate,
    required this.monthLabel,
    required this.today,
    required this.dailyProgress,
    this.skippedDays = const {},
  });

  static const List<String> _weekInitials = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(monthDate.year, monthDate.month + 1, 0).day;
    final leadingEmpty = monthDate.weekday % 7;
    final totalCells = leadingEmpty + daysInMonth;
    final rows = (totalCells / 7).ceil();
    final borderColor = AppTheme.borderColor(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Text(
            monthLabel,
            style: TextStyle(
              color: AppTheme.textPrimaryColor(context),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const VGapSm(),
          Row(
            children: _weekInitials
                .map(
                  (d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: TextStyle(
                          color: AppTheme.textSecondaryColor(context),
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const VGapXs(),
          for (int r = 0; r < rows; r++)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: List.generate(7, (c) {
                  final cellIndex = r * 7 + c;
                  final day = cellIndex - leadingEmpty + 1;
                  if (day < 1 || day > daysInMonth) {
                    return const Expanded(child: SizedBox(height: 30));
                  }
                  final date = DateTime(monthDate.year, monthDate.month, day);
                  final dateKey = ActivityStreakCard.dateKey(date);
                  final isSkipped = !date.isAfter(today) && skippedDays.contains(dateKey);
                  final progress = date.isAfter(today)
                      ? 0.0
                      : (dailyProgress[dateKey] ?? 0.0);

                  Widget cellContent;
                  if (progress >= 1.0) {
                    cellContent = Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 15,
                      ),
                    );
                  } else if (isSkipped) {
                    cellContent = Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(
                        color: AppTheme.warningColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.double_arrow_rounded,
                        color: Colors.white,
                        size: 14,
                      ),
                    );
                  } else if (progress > 0.0) {
                    cellContent = SizedBox(
                      width: 26,
                      height: 26,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CircularProgressIndicator(
                            value: progress,
                            strokeWidth: 2.5,
                            strokeCap: StrokeCap.round,
                            color: AppTheme.primaryColor,
                            backgroundColor: borderColor.withValues(alpha: 0.35),
                          ),
                          Text(
                            '$day',
                            style: TextStyle(
                              color: AppTheme.textPrimaryColor(context),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  } else {
                    cellContent = Container(
                      width: 26,
                      height: 26,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: borderColor.withValues(alpha: 0.35),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        '$day',
                        style: TextStyle(
                          color: AppTheme.textSecondaryColor(context),
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  }

                  return Expanded(
                    child: SizedBox(
                      height: 30,
                      child: Center(child: cellContent),
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }
}
