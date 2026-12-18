import 'package:flutter/material.dart';
import 'package:log/core/core_ui.dart';

class BudgetProgressBar extends StatelessWidget {
  final double percent;
  final double? alertThreshold; // Nullable for safety against VM state mismatches
  final Color statusColor;
  final double minHeight;

  const BudgetProgressBar({
    super.key,
    required this.percent,
    this.alertThreshold,
    required this.statusColor,
    this.minHeight = 6,
  });

  @override
  Widget build(BuildContext context) {
    final double safeThreshold = alertThreshold ?? 0.7;
    const double circleSize = 10.0; // Clean, visible circular indicator size

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        final thresholdX = totalWidth * safeThreshold;

        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerLeft,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(minHeight / 2),
              child: LinearProgressIndicator(
                value: percent,
                backgroundColor: AppTheme.textPrimaryColor(context).withValues(alpha: 0.05),
                valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                minHeight: minHeight,
              ),
            ),
            // Simple circular dot indicator at the threshold position with an interactive Tooltip
            Positioned(
              left: thresholdX - 12,
              top: (minHeight / 2) - 12,
              child: Tooltip(
                message: '${(safeThreshold * 100).round()}%',
                triggerMode: TooltipTriggerMode.tap,
                preferBelow: false,
                verticalOffset: 12,
                decoration: BoxDecoration(
                  color: AppTheme.warningColor,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                textStyle: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Container(
                  width: 24,
                  height: 24,
                  color: Colors.transparent, // Expanded tap target
                  alignment: Alignment.center,
                  child: Container(
                    width: circleSize,
                    height: circleSize,
                    decoration: BoxDecoration(
                      color: AppTheme.warningColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.surface(context),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 2,
                          offset: const Offset(0, 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
