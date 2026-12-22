import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/hour_log_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/app_spacers.dart';
import '../widgets/full_screen_page.dart';
import 'activity_streak_history_screen.dart';

/// Hours considered a "full" logged day when painting calendar intensity.
const int kHourLogDailyTargetMinutes = 8 * 60;

int _dateKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

/// Builds a `dateKey -> 0..1 progress` map from hour log entries.
///
/// Minutes are split across midnight so a session that spans two days is
/// attributed to both days proportionally.
Map<int, double> buildHourLogDailyProgressMap(
  List<HourLogEntry> logs, {
  int dailyTargetMinutes = kHourLogDailyTargetMinutes,
}) {
  final minutesByDay = <int, int>{};
  for (final entry in logs) {
    if (!entry.endTime.isAfter(entry.startTime)) continue;
    DateTime cursor = DateTime(
      entry.startTime.year,
      entry.startTime.month,
      entry.startTime.day,
    );
    while (cursor.isBefore(entry.endTime)) {
      final dayEnd = cursor.add(const Duration(days: 1));
      final segmentStart =
          entry.startTime.isAfter(cursor) ? entry.startTime : cursor;
      final segmentEnd =
          entry.endTime.isBefore(dayEnd) ? entry.endTime : dayEnd;
      final minutes = segmentEnd.difference(segmentStart).inMinutes;
      if (minutes > 0) {
        final key = _dateKey(cursor);
        minutesByDay[key] = (minutesByDay[key] ?? 0) + minutes;
      }
      cursor = dayEnd;
    }
  }

  final target =
      dailyTargetMinutes > 0 ? dailyTargetMinutes : kHourLogDailyTargetMinutes;
  return {
    for (final e in minutesByDay.entries) e.key: (e.value / target).clamp(0.0, 1.0),
  };
}

class HourLogHistoryMonthsScreen extends StatefulWidget {
  final List<HourLogEntry> logs;

  const HourLogHistoryMonthsScreen({
    super.key,
    required this.logs,
  });

  @override
  State<HourLogHistoryMonthsScreen> createState() =>
      _HourLogHistoryMonthsScreenState();
}

class _HourLogHistoryMonthsScreenState extends State<HourLogHistoryMonthsScreen> {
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
    _dailyProgress = buildHourLogDailyProgressMap(widget.logs);

    DateTime earliest = _today;
    for (final entry in widget.logs) {
      if (entry.startTime.isBefore(earliest)) earliest = entry.startTime;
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
      title: 'Hour Log History',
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
              );
            },
          ),
        ),
      ],
    );
  }
}
