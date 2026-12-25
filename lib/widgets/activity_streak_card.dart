import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'app_spacers.dart';
import '../models/activity.dart';
import '../models/check_in.dart';
import '../models/task.dart';

class ActivityStreakCard extends StatelessWidget {
  final Activity activity;
  final List<CheckIn> checkIns;
  final List<Task> tasks;
  final DateTime? referenceDate;

  const ActivityStreakCard({
    super.key,
    required this.activity,
    required this.checkIns,
    required this.tasks,
    this.referenceDate,
  });

  static const List<String> _weekLetters = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final ref = referenceDate != null
        ? DateTime(referenceDate!.year, referenceDate!.month, referenceDate!.day)
        : today;

    final dailyProgress = buildDailyProgressMap(activity, checkIns, tasks);
    final (currentStreak, longestStreak) =
        computeStreaks(activity, checkIns, tasks, dailyProgress, today);

    // Week starting on Sunday (S M T W T F S)
    final daysFromSunday = ref.weekday % 7;
    final weekStart = ref.subtract(Duration(days: daysFromSunday));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.borderColor(context),
        ),
      ),
      child: Row(
        children: [
          // Left: Flame + Longest Streak
          SizedBox(
            width: 84,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                StreakFlameBadge(days: longestStreak),
                const VGapXs(),
                Text(
                  'LONGEST STREAK',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppTheme.textSecondaryColor(context),
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 1,
            height: 76,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            color: AppTheme.borderColor(context).withValues(alpha: 0.5),
          ),
          // Right: Current streak + 7-day circular rings
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$currentStreak ${currentStreak == 1 ? 'day' : 'days'} streak',
                  style: TextStyle(
                    color: AppTheme.primaryAccentColor(context),
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const VGapMd(),
                Builder(
                  builder: (context) {
                    final skippedDays = buildSkippedDaysSet(checkIns);
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: List.generate(7, (index) {
                        final date = weekStart.add(Duration(days: index));
                        final isToday = date == today;
                        final key = _dateKey(date);
                        final isSkipped =
                            !date.isAfter(today) && skippedDays.contains(key);
                        final progress = date.isAfter(today)
                            ? 0.0
                            : (dailyProgress[key] ?? 0.0);
                        return Expanded(
                          child: _WeekDayRing(
                            label: _weekLetters[index],
                            progress: progress,
                            isToday: isToday,
                            isSkipped: isSkipped,
                          ),
                        );
                      }),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static int dateKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  static int _dateKey(DateTime d) => dateKey(d);

  static bool isScheduledDay(Activity activity, DateTime date) {
    if (activity.startDate != null) {
      final start = DateTime(
        activity.startDate!.year,
        activity.startDate!.month,
        activity.startDate!.day,
      );
      if (date.isBefore(start)) return false;
    }
    if (activity.endDate != null) {
      final end = DateTime(
        activity.endDate!.year,
        activity.endDate!.month,
        activity.endDate!.day,
      );
      if (date.isAfter(end)) return false;
    }
    if (activity.repeatDays.isEmpty) return true;
    return activity.repeatDays.contains(date.weekday);
  }

  static Set<int> buildSkippedDaysSet(List<CheckIn> checkIns) {
    return {
      for (final c in checkIns)
        if (c.skipped) _dateKey(c.timestamp),
    };
  }

  static Map<int, double> buildDailyProgressMap(
    Activity activity,
    List<CheckIn> checkIns,
    List<Task> tasks,
  ) {
    final Map<int, List<CheckIn>> checkInsByDay = {};
    for (final c in checkIns) {
      if (c.checked && !c.skipped) {
        final key = _dateKey(c.timestamp);
        checkInsByDay.putIfAbsent(key, () => []).add(c);
      }
    }

    final Map<int, Task> tasksByDay = {};
    for (final t in tasks) {
      final key = _dateKey(t.timestamp);
      tasksByDay.putIfAbsent(key, () => t);
    }

    final allKeys = <int>{...checkInsByDay.keys, ...tasksByDay.keys};
    final Map<int, double> progressMap = {};

    for (final key in allKeys) {
      if (activity.trackingType == 'multiple') {
        final task = tasksByDay[key];
        if (task != null) {
          if (task.subTasks.isEmpty) {
            progressMap[key] = task.checked ? 1.0 : 0.0;
          } else {
            final checkedCount = task.subTasks.where((st) => st.checked).length;
            progressMap[key] = (checkedCount / task.subTasks.length).clamp(0.0, 1.0);
          }
        } else {
          final dayCheckIns = checkInsByDay[key] ?? const [];
          final totalTemplates = activity.subTaskTemplates.length;
          if (totalTemplates > 0) {
            final uniqueNames = dayCheckIns.map((c) => c.subTaskName ?? c.id).toSet().length;
            progressMap[key] = (uniqueNames / totalTemplates).clamp(0.0, 1.0);
          } else if (activity.targetCount > 0) {
            progressMap[key] = (dayCheckIns.length / activity.targetCount).clamp(0.0, 1.0);
          } else {
            progressMap[key] = dayCheckIns.isNotEmpty ? 1.0 : 0.0;
          }
        }
      } else {
        final dayCheckIns = checkInsByDay[key] ?? const [];
        final target = activity.targetCount > 0 ? activity.targetCount : 1;
        progressMap[key] = (dayCheckIns.length / target).clamp(0.0, 1.0);
      }
    }

    return progressMap;
  }

  static (int, int) computeStreaks(
    Activity activity,
    List<CheckIn> checkIns,
    List<Task> tasks,
    Map<int, double> dailyProgress,
    DateTime today,
  ) {
    final DateTime? startBound = activity.startDate != null
        ? DateTime(activity.startDate!.year, activity.startDate!.month, activity.startDate!.day)
        : null;
    final DateTime? endBound = activity.endDate != null
        ? DateTime(activity.endDate!.year, activity.endDate!.month, activity.endDate!.day)
        : null;

    DateTime earliest = today.subtract(const Duration(days: 365));
    for (final c in checkIns) {
      final d = DateTime(c.timestamp.year, c.timestamp.month, c.timestamp.day);
      if (d.isBefore(earliest)) earliest = d;
    }
    for (final t in tasks) {
      final d = DateTime(t.timestamp.year, t.timestamp.month, t.timestamp.day);
      if (d.isBefore(earliest)) earliest = d;
    }

    int currentStreak = 0;
    final bool isOutOfRange =
        (startBound != null && today.isBefore(startBound)) ||
        (endBound != null && today.isAfter(endBound));

    if (!isOutOfRange) {
      final todayDone = (dailyProgress[_dateKey(today)] ?? 0.0) >= 1.0;
      DateTime cursor = todayDone ? today : today.subtract(const Duration(days: 1));
      final DateTime minCursor =
          startBound != null && startBound.isAfter(earliest) ? startBound : earliest;

      while (!cursor.isBefore(minCursor)) {
        final done = (dailyProgress[_dateKey(cursor)] ?? 0.0) >= 1.0;
        if (done) {
          currentStreak++;
        } else if (isScheduledDay(activity, cursor)) {
          break;
        }
        cursor = cursor.subtract(const Duration(days: 1));
      }
    }

    int longestStreak = currentStreak;
    int running = 0;
    DateTime scan = earliest;
    while (!scan.isAfter(today)) {
      final done = (dailyProgress[_dateKey(scan)] ?? 0.0) >= 1.0;
      if (done) {
        running++;
        if (running > longestStreak) longestStreak = running;
      } else if (isScheduledDay(activity, scan)) {
        running = 0;
      }
      scan = scan.add(const Duration(days: 1));
    }

    return (currentStreak, longestStreak);
  }
}

class StreakFlameBadge extends StatelessWidget {
  final int days;

  const StreakFlameBadge({super.key, required this.days});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 54,
      height: 62,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(54, 62),
            painter: _FlamePainter(color: AppTheme.primaryColor),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$days',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  days == 1 ? 'DAY' : 'DAYS',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                    height: 1.0,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FlamePainter extends CustomPainter {
  final Color color;

  const _FlamePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(w * 0.50, 0)
      ..cubicTo(w * 0.56, h * 0.14, w * 0.72, h * 0.22, w * 0.78, h * 0.36)
      ..cubicTo(w * 0.84, h * 0.28, w * 0.88, h * 0.24, w * 0.89, h * 0.22)
      ..cubicTo(w * 0.96, h * 0.38, w * 1.00, h * 0.58, w * 0.92, h * 0.76)
      ..cubicTo(w * 0.84, h * 0.93, w * 0.68, h * 1.00, w * 0.50, h * 1.00)
      ..cubicTo(w * 0.30, h * 1.00, w * 0.14, h * 0.92, w * 0.06, h * 0.74)
      ..cubicTo(w * -0.02, h * 0.54, w * 0.06, h * 0.32, w * 0.20, h * 0.20)
      ..cubicTo(w * 0.19, h * 0.29, w * 0.23, h * 0.35, w * 0.27, h * 0.38)
      ..cubicTo(w * 0.31, h * 0.22, w * 0.40, h * 0.10, w * 0.50, 0)
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _FlamePainter oldDelegate) => oldDelegate.color != color;
}

class _WeekDayRing extends StatelessWidget {
  final String label;
  final double progress;
  final bool isToday;
  final bool isSkipped;

  const _WeekDayRing({
    required this.label,
    required this.progress,
    required this.isToday,
    this.isSkipped = false,
  });

  @override
  Widget build(BuildContext context) {
    final baseBorder = AppTheme.borderColor(context);
    final isComplete = progress >= 1.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 22,
          height: 22,
          child: isComplete
              ? Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppTheme.primaryColor,
                      width: 1.7,
                    ),
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 13,
                    color: AppTheme.primaryColor,
                  ),
                )
              : isSkipped
                  ? Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppTheme.warningColor.withValues(alpha: 0.16),
                        border: Border.all(
                          color: AppTheme.warningColor,
                          width: 1.7,
                        ),
                      ),
                      child: const Icon(
                        Icons.double_arrow_rounded,
                        size: 12,
                        color: AppTheme.warningColor,
                      ),
                    )
                  : CustomPaint(
                      painter: _RingProgressPainter(
                        progress: progress.clamp(0.0, 1.0),
                        trackColor: baseBorder,
                        progressColor: AppTheme.primaryColor,
                      ),
                    ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: isToday ? FontWeight.w800 : FontWeight.w500,
            color: isToday
                ? AppTheme.textPrimaryColor(context)
                : AppTheme.textSecondaryColor(context),
          ),
        ),
      ],
    );
  }
}

class _RingProgressPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color progressColor;

  const _RingProgressPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 1.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final arcPaint = Paint()
        ..color = progressColor
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * progress, false, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.progressColor != progressColor;
  }
}
