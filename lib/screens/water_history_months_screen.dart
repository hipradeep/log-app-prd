import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/water_log_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/app_spacers.dart';
import '../widgets/full_screen_page.dart';
import 'activity_streak_history_screen.dart';

Map<int, double> buildWaterDailyProgressMap(
  List<WaterLogEntry> logs,
  double dailyGoal,
) {
  final totalsByDay = <int, double>{};
  for (final entry in logs) {
    final key = entry.timestamp.year * 10000 +
        entry.timestamp.month * 100 +
        entry.timestamp.day;
    totalsByDay[key] = (totalsByDay[key] ?? 0.0) + entry.amount;
  }

  final safeGoal = dailyGoal > 0 ? dailyGoal : 2500.0;
  return {
    for (final e in totalsByDay.entries)
      e.key: (e.value / safeGoal).clamp(0.0, 1.0),
  };
}

class WaterHistoryMonthsScreen extends StatefulWidget {
  final List<WaterLogEntry> logs;
  final double dailyGoal;

  const WaterHistoryMonthsScreen({
    super.key,
    required this.logs,
    required this.dailyGoal,
  });

  @override
  State<WaterHistoryMonthsScreen> createState() =>
      _WaterHistoryMonthsScreenState();
}

class _WaterHistoryMonthsScreenState extends State<WaterHistoryMonthsScreen> {
  static final DateFormat _monthLabelFormat = DateFormat('MMMM yyyy');

  late final DateTime _today;
  late final Map<int, double> _dailyProgress;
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
    _dailyProgress = buildWaterDailyProgressMap(widget.logs, widget.dailyGoal);

    DateTime earliest = _today;
    for (final entry in widget.logs) {
      if (entry.timestamp.isBefore(earliest)) earliest = entry.timestamp;
    }

    _minStartMonth = DateTime(earliest.year, earliest.month, 1);
    _minYear = _minStartMonth.year;
    _maxYear = _today.year;
    _selectedYear = _maxYear;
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
      title: 'Water History',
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
            separatorBuilder: (_, __) => const VGapMd(),
            itemBuilder: (context, index) {
              final monthDate = _monthsForSelectedYear[index];
              return ActivityMonthCalendarCard(
                key: ValueKey('${monthDate.year}_${monthDate.month}'),
                monthDate: monthDate,
                monthLabel: _monthLabelFormat.format(monthDate),
                today: _today,
                dailyProgress: _dailyProgress,
              );
            },
          ),
        ),
      ],
    );
  }
}
