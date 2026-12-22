import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../controllers/fasting_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/app_provider.dart';
import '../widgets/app_spacers.dart';
import '../widgets/app_toast.dart';
import '../widgets/full_screen_page.dart';
import 'activity_streak_history_screen.dart';
import 'fasting_history_months_screen.dart';

class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key});

  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  late final FastingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = FastingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppProvider<FastingController>(
      notifier: _controller,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return FullScreenPage(
            title: 'Fasting',
            showBackButton: true,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            actions: [
              _FastingGoalAppBarPill(controller: _controller),
            ],
            children: [
              if (_controller.isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                const Column(
                  children: [
                    VGapSm(),
                    _FastingProgressRing(),
                    VGapLg(),
                    _FastingActionAndTimes(),
                    VGapMd(),
                    _FastingGoalPresets(),
                    VGapLg(),
                    _FastingCurrentMonthSection(),
                    VGapXl(),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _FastingStage {
  final int hour;
  final String emoji;

  const _FastingStage(this.hour, this.emoji);
}

const List<_FastingStage> _fastingStages = [
  _FastingStage(0, '💧'),
  _FastingStage(4, '⚡'),
  _FastingStage(8, '🔥'),
  _FastingStage(12, '✨'),
  _FastingStage(16, '🧹'),
];

class _FastingProgressRing extends StatelessWidget {
  const _FastingProgressRing();

  String _formatHoursMinutes(Duration d) {
    final hours = d.inHours;
    final mins = d.inMinutes % 60;
    return '${hours}h ${mins.toString().padLeft(2, '0')}m';
  }

  String _formatRemaining(Duration d) {
    if (d.inDays > 0) {
      final days = d.inDays;
      final hours = d.inHours % 24;
      final mins = d.inMinutes % 60;
      return '${days}d ${hours}h ${mins.toString().padLeft(2, '0')}m';
    }
    return _formatHoursMinutes(d);
  }

  String _currentStageEmoji(double elapsedHours) {
    String emoji = _fastingStages.first.emoji;
    for (final stage in _fastingStages) {
      if (elapsedHours >= stage.hour) emoji = stage.emoji;
    }
    return emoji;
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch<FastingController>(context);
    final active = controller.activeFast;
    final targetHours = controller.targetHours;
    final progress = controller.progress;
    final elapsed = active?.elapsed ?? Duration.zero;
    final elapsedHours = active?.durationHours ?? 0.0;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trackColor = isDark
        ? AppTheme.borderColor(context).withValues(alpha: 0.3)
        : const Color(0xFFE9ECF2);

    const double ringSize = 264.0;
    const double strokeWidth = 26.0;
    const double badgeRadius = (ringSize - strokeWidth) / 2;

    final String remainingText;
    if (active == null) {
      remainingText = 'Goal ${targetHours}h';
    } else if (progress >= 1.0) {
      remainingText = 'Goal reached!';
    } else {
      final rem = Duration(hours: targetHours) - elapsed;
      remainingText = _formatRemaining(rem.isNegative ? Duration.zero : rem);
    }

    return Center(
      child: RepaintBoundary(
        child: SizedBox(
          width: ringSize,
          height: ringSize,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(ringSize, ringSize),
                painter: _FastingRingPainter(
                  progress: active != null ? progress : 0.0,
                  trackColor: trackColor,
                  strokeWidth: strokeWidth,
                ),
              ),
              // Stage milestone badges around the ring
              for (final stage in _fastingStages)
                if (stage.hour <= targetHours)
                  _buildStageBadge(
                    context: context,
                    stage: stage,
                    targetHours: targetHours,
                    elapsedHours: active != null ? elapsedHours : -1,
                    ringSize: ringSize,
                    radius: badgeRadius,
                  ),
              // Inner elapsed readout
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    active != null ? _currentStageEmoji(elapsedHours) : '⏱️',
                    style: const TextStyle(fontSize: 22),
                  ),
                  const VGapXs(),
                  Text(
                    active != null ? 'Fasting for' : 'Ready to fast',
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.textSecondaryColor(context),
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    active != null
                        ? _formatRemaining(elapsed)
                        : '${targetHours}h 00m',
                    style: AppTheme.headingMedium.copyWith(
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  if (active != null) ...[
                    Text(
                      '${(elapsed.inSeconds % 60).toString().padLeft(2, '0')}s',
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textSecondaryColor(context),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const VGapSm(),
                  SizedBox(
                    width: 90,
                    child: Divider(
                      color: AppTheme.borderColor(context),
                      height: 1,
                    ),
                  ),
                  const VGapSm(),
                  if (active != null && progress >= 1.0) ...[
                    Text(
                      '✨ Complete ✨',
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textPrimaryColor(context),
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'You can finish fast!',
                      style: AppTheme.bodyMicro.copyWith(
                        color: AppTheme.textSecondaryColor(context),
                        fontSize: 11.5,
                      ),
                    ),
                  ] else ...[
                    Text(
                      active != null ? 'Remaining' : 'Target',
                      style: AppTheme.bodyMicro.copyWith(
                        color: AppTheme.textSecondaryColor(context),
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      remainingText,
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textPrimaryColor(context),
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStageBadge({
    required BuildContext context,
    required _FastingStage stage,
    required int targetHours,
    required double elapsedHours,
    required double ringSize,
    required double radius,
  }) {
    final fraction = targetHours > 0 ? (stage.hour / targetHours).clamp(0.0, 0.96) : 0.0;
    final angle = -math.pi / 2 + fraction * 2 * math.pi;
    final cx = ringSize / 2 + radius * math.cos(angle);
    final cy = ringSize / 2 + radius * math.sin(angle);
    final reached = elapsedHours >= stage.hour;

    return Positioned(
      left: cx - 11,
      top: cy - 11,
      child: Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: reached
              ? Colors.white
              : AppTheme.surface(context).withValues(alpha: 0.9),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 4,
            ),
          ],
        ),
        child: Opacity(
          opacity: reached ? 1.0 : 0.45,
          child: Text(stage.emoji, style: const TextStyle(fontSize: 11)),
        ),
      ),
    );
  }
}

class _FastingRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final double strokeWidth;

  const _FastingRingPainter({
    required this.progress,
    required this.trackColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0.0) return;

    final sweepAngle = progress.clamp(0.02, 1.0) * 2 * math.pi;
    const startAngle = -math.pi / 2;

    final gradient = SweepGradient(
      startAngle: 0,
      endAngle: 2 * math.pi,
      transform: const GradientRotation(startAngle),
      colors: const [
        Color(0xFF0052D4),
        Color(0xFF4338CA),
        Color(0xFF7E22CE),
        Color(0xFFBE185D),
      ],
      stops: const [0.0, 0.35, 0.7, 1.0],
    );

    final arcPaint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, startAngle, sweepAngle, false, arcPaint);

    // Leading white dot at tip of progress arc
    final tipAngle = startAngle + sweepAngle;
    final tipOffset = Offset(
      center.dx + radius * math.cos(tipAngle),
      center.dy + radius * math.sin(tipAngle),
    );
    canvas.drawCircle(
      tipOffset,
      3.5,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_FastingRingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

class _FastingActionAndTimes extends StatelessWidget {
  const _FastingActionAndTimes();

  static final DateFormat _timeFormat = DateFormat('h:mm a');
  static final DateFormat _dateFormat = DateFormat('EEE d MMM');

  String _dayLabel(DateTime dt) => _dateFormat.format(dt);

  Future<void> _editStartTime(BuildContext context, FastingController controller) async {
    final active = controller.activeFast;
    final currentStart = active?.startTime ?? controller.pendingStartTime ?? DateTime.now();
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: currentStart.isAfter(now) ? now : currentStart,
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now,
    );
    if (pickedDate == null || !context.mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(currentStart),
    );
    if (pickedTime == null || !context.mounted) return;
    final updated = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    if (updated.isAfter(DateTime.now())) {
      AppToast.show(
        context: context,
        message: 'Start time cannot be in the future',
        backgroundColor: AppTheme.warningColor,
      );
      return;
    }
    if (active != null) {
      await controller.updateStartTime(updated);
    } else {
      controller.setPendingStartTime(updated);
    }
  }

  Future<void> _editEndTime(
    BuildContext context,
    FastingController controller,
    DateTime startTime,
    DateTime currentEnd,
  ) async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: currentEnd.isBefore(startTime) ? startTime : currentEnd,
      firstDate: DateTime(startTime.year, startTime.month, startTime.day),
      lastDate: startTime.add(const Duration(days: 7)),
    );
    if (pickedDate == null || !context.mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(currentEnd),
    );
    if (pickedTime == null || !context.mounted) return;
    final updatedEnd = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    if (!updatedEnd.isAfter(startTime)) {
      AppToast.show(
        context: context,
        message: 'End time must be after start time',
        backgroundColor: AppTheme.warningColor,
      );
      return;
    }
    final hours = (updatedEnd.difference(startTime).inMinutes / 60.0)
        .round()
        .clamp(1, 72);
    await controller.updateGoalHours(hours);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch<FastingController>(context);
    final active = controller.activeFast;
    final startTime = active?.startTime ?? controller.pendingStartTime ?? DateTime.now();
    final endTime = startTime.add(Duration(hours: controller.targetHours));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: active != null
                  ? controller.endActiveFast
                  : () => controller.startFast(),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0052D4),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              child: Text(
                active != null ? 'End Fast' : 'Start Fast',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ),
        const VGapMd(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            InkWell(
              onTap: () => _editStartTime(context, controller),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Start',
                          style: AppTheme.bodySmall.copyWith(
                            color: AppTheme.textSecondaryColor(context),
                            fontSize: 12,
                          ),
                        ),
                        const HGapXs(),
                        Icon(
                          Icons.edit_rounded,
                          size: 13,
                          color: AppTheme.textSecondaryColor(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_dayLabel(startTime)}\n${_timeFormat.format(startTime)}',
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textPrimaryColor(context),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            InkWell(
              onTap: () => _editEndTime(context, controller, startTime, endTime),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.edit_rounded,
                          size: 13,
                          color: AppTheme.textSecondaryColor(context),
                        ),
                        const HGapXs(),
                        Text(
                          'End',
                          style: AppTheme.bodySmall.copyWith(
                            color: AppTheme.textSecondaryColor(context),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_dayLabel(endTime)}\n${_timeFormat.format(endTime)}',
                      textAlign: TextAlign.end,
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textPrimaryColor(context),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _FastingGoalPresets extends StatelessWidget {
  const _FastingGoalPresets();

  static const List<int> _presetHours = [14, 16, 18, 20];

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch<FastingController>(context);
    final goalHours = controller.settings.goalHours;

    return Row(
      children: [
        for (int i = 0; i < _presetHours.length; i++) ...[
          if (i > 0) const HGapSm(),
          Expanded(
            child: _GoalPresetChip(
              hours: _presetHours[i],
              isSelected: goalHours == _presetHours[i],
              onTap: () => controller.updateGoalHours(_presetHours[i]),
            ),
          ),
        ],
      ],
    );
  }
}

class _GoalPresetChip extends StatelessWidget {
  final int hours;
  final bool isSelected;
  final VoidCallback onTap;

  const _GoalPresetChip({
    required this.hours,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primaryColor.withValues(alpha: 0.2)
              : AppTheme.surface(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppTheme.primaryColor : AppTheme.borderColor(context),
          ),
        ),
        child: Text(
          '${hours}h',
          style: TextStyle(
            color: isSelected ? AppTheme.primaryColor : AppTheme.textPrimaryColor(context),
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _FastingCurrentMonthSection extends StatelessWidget {
  const _FastingCurrentMonthSection();

  static final DateFormat _monthLabelFormat = DateFormat('MMMM yyyy');

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch<FastingController>(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final currentMonth = DateTime(now.year, now.month, 1);
    final dailyProgress = buildFastingDailyProgressMap(controller.logs);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.calendar_month_rounded,
              color: AppTheme.primaryAccentColor(context),
              size: 16,
            ),
            const HGapSm(),
            Text(
              'THIS MONTH',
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
            monthDate: currentMonth,
            monthLabel: _monthLabelFormat.format(currentMonth),
            today: today,
            dailyProgress: dailyProgress,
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
                  builder: (_) => FastingHistoryMonthsScreen(
                    logs: controller.logs,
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
      ],
    );
  }
}

class _FastingGoalAppBarPill extends StatelessWidget {
  final FastingController controller;

  const _FastingGoalAppBarPill({required this.controller});

  void _showGoalDialog(BuildContext context) {
    final textController = TextEditingController(
      text: controller.settings.goalHours.toString(),
    );
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Set Fasting Goal',
          style: TextStyle(
            color: AppTheme.textPrimaryColor(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: TextField(
          controller: textController,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'e.g. 16',
            suffixText: 'hours',
            filled: true,
            fillColor: AppTheme.subtleFillColor(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondaryColor(context)),
            ),
          ),
          TextButton(
            onPressed: () {
              final hours = int.tryParse(textController.text);
              if (hours != null && hours > 0 && hours <= 72) {
                controller.updateGoalHours(hours);
              }
              Navigator.pop(context);
            },
            child: Text(
              'Save',
              style: TextStyle(
                color: AppTheme.primaryAccentColor(context),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _showGoalDialog(context),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.surface(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.borderColor(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${controller.targetHours}:00',
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.primaryAccentColor(context),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const HGapXs(),
            Icon(
              Icons.edit_rounded,
              size: 13,
              color: AppTheme.primaryAccentColor(context),
            ),
          ],
        ),
      ),
    );
  }
}
