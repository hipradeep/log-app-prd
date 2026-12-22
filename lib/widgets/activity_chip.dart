import 'package:flutter/material.dart';
import '../models/activity.dart';
import '../models/day_plan_item.dart';
import '../screens/manage_labels_screen.dart';
import '../theme/app_theme.dart';

class ActivityChip extends StatefulWidget {
  final Activity activity;
  final int todayCount;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool isSkipped;
  final bool isSelected;
  final int? targetCountOverride;
  final bool? isCompletedOverride;
  final DayPlanPriority? priority;
  final Color? pastelColor;
  final bool isV2;

  const ActivityChip({
    super.key,
    required this.activity,
    required this.todayCount,
    required this.onTap,
    this.onLongPress,
    this.isSkipped = false,
    this.isSelected = false,
    this.targetCountOverride,
    this.isCompletedOverride,
    this.priority,
    this.pastelColor,
    this.isV2 = false,
  });

  @override
  State<ActivityChip> createState() => _ActivityChipState();
}

class _ActivityChipState extends State<ActivityChip>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _scaleAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.elasticOut,
    );
    if (widget.isSelected) {
      _animController.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(ActivityChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected != oldWidget.isSelected) {
      if (widget.isSelected) {
        _animController.forward(from: 0);
      } else {
        _animController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final todayCount = widget.todayCount;
    final isSkipped = widget.isSkipped;
    final targetCount = widget.targetCountOverride ?? activity.targetCount;
    final isMultiple = targetCount > 1;
    final isCompleted = widget.isCompletedOverride ?? (todayCount >= targetCount && !isSkipped);
    final double progress = targetCount > 0
        ? (isSkipped ? 1.0 : (todayCount / targetCount).clamp(0.0, 1.0))
        : 0.0;
    final isSelected = widget.isSelected;

    final Color typeColor;
    if (isSkipped) {
      typeColor = AppTheme.warningColor;
    } else {
      switch (activity.trackingType) {
        case 'multiple':
          typeColor = AppTheme.secondaryColor;
          break;
        case 'single':
        default:
          typeColor = AppTheme.primaryColor;
          break;
      }
    }

    final Color accentColor = isSkipped
        ? AppTheme.warningColor
        : (isCompleted
            ? AppTheme.successColor
            : (widget.pastelColor ?? typeColor));
    final bool isDark = AppTheme.isDarkMode(context);
    final bool hasEmoji =
        activity.symbolValue != null && activity.symbolValue!.isNotEmpty;

    Widget leadingIcon;
    if (isSelected && !isSkipped) {
      leadingIcon = ScaleTransition(
        scale: _scaleAnim,
        child: SizedBox(
          width: 22,
          height: 22,
          child: Checkbox(
            value: true,
            onChanged: (_) => widget.onLongPress?.call(),
            activeColor: AppTheme.successColor,
            checkColor: Colors.white,
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      );
    } else {
      final Color? priorityColor = widget.priority == null
          ? null
          : switch (widget.priority!) {
              DayPlanPriority.high => AppTheme.errorColor,
              DayPlanPriority.medium => AppTheme.warningColor,
              DayPlanPriority.low => AppTheme.primaryColor,
            };
      final Color dotColor = (!isCompleted && !isSkipped && priorityColor != null)
          ? priorityColor
          : accentColor.withValues(alpha: 0.7);
      final double dotSize = (!isCompleted && !isSkipped && priorityColor != null)
          ? 7.0
          : 5.0;

      leadingIcon = SizedBox(
        width: 22,
        height: 22,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CircularProgressIndicator(
              value: progress,
              strokeWidth: 2.5,
              backgroundColor: AppTheme.borderColor(context),
              valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            ),
            if (isSkipped)
              Icon(
                Icons.double_arrow_rounded,
                color: accentColor,
                size: 12,
              )
            else if (isCompleted)
              Icon(
                Icons.check_rounded,
                color: accentColor,
                size: 12,
              )
            else
              Container(
                width: dotSize,
                height: dotSize,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
      );
    }

    if (!widget.isV2) {
      final Color v1Accent = isSkipped
          ? AppTheme.warningColor
          : (isCompleted ? AppTheme.successColor : typeColor);
      return GestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected && !isSkipped
                ? AppTheme.successColor.withValues(alpha: 0.15)
                : typeColor.withValues(alpha: isCompleted || isSkipped ? 0.12 : 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected && !isSkipped
                  ? AppTheme.successColor.withValues(alpha: 0.4)
                  : v1Accent.withValues(alpha: isCompleted || isSkipped ? 0.35 : 0.2),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isSelected && !isSkipped
                    ? AppTheme.successColor.withValues(alpha: 0.2)
                    : typeColor.withValues(alpha: isCompleted || isSkipped ? 0.15 : 0.06),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              leadingIcon,
              const SizedBox(width: 8),
              if (hasEmoji) ...[
                HourLogLabelConfig.buildSymbol(
                  activity.symbolValue!,
                  size: 14,
                  color: v1Accent,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                activity.name,
                style: AppTheme.bodySmall.copyWith(
                  color: isSkipped
                      ? AppTheme.warningColor.withValues(alpha: 0.9)
                      : (isSelected || isCompleted
                          ? AppTheme.successColor.withValues(alpha: 0.9)
                          : Theme.of(context).textTheme.bodyLarge?.color),
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                  decoration: isSkipped ? TextDecoration.lineThrough : null,
                ),
              ),
              if (isMultiple && !isSkipped) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: v1Accent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$todayCount/$targetCount',
                    style: TextStyle(
                      color: v1Accent,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    final Color? priorityColor = widget.priority == null
        ? null
        : switch (widget.priority!) {
            DayPlanPriority.high => AppTheme.errorColor,
            DayPlanPriority.medium => AppTheme.warningColor,
            DayPlanPriority.low => AppTheme.primaryColor,
          };

    return GestureDetector(
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        height: 62,
        decoration: BoxDecoration(
          color: isSelected && !isSkipped
              ? AppTheme.successColor.withValues(alpha: isDark ? 0.22 : 0.14)
              : accentColor.withValues(
                  alpha: isDark
                      ? (isCompleted || isSkipped ? 0.18 : 0.13)
                      : (isCompleted || isSkipped ? 0.12 : 0.085),
                ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected && !isSkipped
                ? AppTheme.successColor.withValues(alpha: 0.45)
                : (isCompleted || isSkipped
                    ? accentColor.withValues(alpha: 0.28)
                    : Colors.transparent),
            width: 1,
          ),
        ),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Center(
                child: Row(
                  children: [
                    if (isSelected && !isSkipped)
                      leadingIcon
                    else if (hasEmoji)
                      HourLogLabelConfig.buildSymbol(
                        activity.symbolValue!,
                        size: 22,
                        color: accentColor,
                      )
                    else
                      leadingIcon,
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        activity.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodySmall.copyWith(
                          color: isSkipped
                              ? AppTheme.warningColor.withValues(alpha: 0.9)
                              : (isSelected || isCompleted
                                  ? AppTheme.successColor.withValues(alpha: 0.95)
                                  : AppTheme.textPrimaryColor(context)),
                          fontWeight: FontWeight.w500,
                          fontSize: 12.5,
                          height: 1.15,
                          decoration:
                              isSkipped ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                    if (isMultiple && !isSkipped) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 2),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$todayCount/$targetCount',
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ] else if (hasEmoji && isCompleted && !isSkipped) ...[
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
            ),
            Positioned(
              right: 8,
              bottom: 4,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (priorityColor != null && !isCompleted && !isSkipped) ...[
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: priorityColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  const Icon(
                    Icons.star_rounded,
                    size: 11,
                    color: Colors.amber,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '${activity.points}',
                    style: AppTheme.bodySmall.copyWith(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondaryColor(context),
                      height: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
