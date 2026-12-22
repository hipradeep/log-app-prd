import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Reusable horizontally scrollable circular duration preset selector
/// (`5m`, `10m`, `15m`, `30m`, `1h`, `2h`, `3h`, `4h`), with an optional
/// leading `Custom` (`+`) circle button.
class DurationPresetSelector extends StatelessWidget {
  static const List<int> defaultPresetMinutes = [
    5,
    10,
    15,
    30,
    60,
    120,
    180,
    240,
  ];

  final int? selectedMinutes;
  final ValueChanged<int> onSelected;
  final bool showCustomButton;
  final bool isCustomSelected;
  final VoidCallback? onCustomTap;
  final VoidCallback? onClear;
  final List<int> presetMinutes;

  const DurationPresetSelector({
    super.key,
    required this.selectedMinutes,
    required this.onSelected,
    this.showCustomButton = false,
    this.isCustomSelected = false,
    this.onCustomTap,
    this.onClear,
    this.presetMinutes = defaultPresetMinutes,
  });

  static String formatLabel(int minutes) {
    return minutes < 60 ? '${minutes}m' : '${minutes ~/ 60}h';
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          if (onClear != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: onClear,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: (selectedMinutes == null || selectedMinutes == 0)
                        ? AppTheme.primaryColor
                        : AppTheme.subtleFillColor(context),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: (selectedMinutes == null || selectedMinutes == 0)
                          ? AppTheme.primaryColor
                          : AppTheme.borderColor(context),
                      width: (selectedMinutes == null || selectedMinutes == 0)
                          ? 1.8
                          : 1,
                    ),
                  ),
                  child: Text(
                    '0',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: (selectedMinutes == null || selectedMinutes == 0)
                          ? Colors.white
                          : AppTheme.textPrimaryColor(context),
                    ),
                  ),
                ),
              ),
            ),
          if (showCustomButton)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: onCustomTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isCustomSelected
                        ? AppTheme.primaryColor
                        : AppTheme.subtleFillColor(context),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isCustomSelected
                          ? AppTheme.primaryColor
                          : AppTheme.borderColor(context),
                      width: isCustomSelected ? 1.8 : 1,
                    ),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 20,
                    color: isCustomSelected
                        ? Colors.white
                        : AppTheme.textSecondaryColor(context)
                            .withValues(alpha: 0.7),
                  ),
                ),
              ),
            ),
          ...List.generate(presetMinutes.length, (index) {
            final minutes = presetMinutes[index];
            final isSelected = !isCustomSelected && selectedMinutes == minutes;
            return Padding(
              padding: EdgeInsets.only(
                right: index < presetMinutes.length - 1 ? 12 : 0,
              ),
              child: GestureDetector(
                onTap: () => onSelected(minutes),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.primaryColor
                        : AppTheme.subtleFillColor(context),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.primaryColor
                          : AppTheme.borderColor(context),
                      width: isSelected ? 1.8 : 1,
                    ),
                  ),
                  child: Text(
                    formatLabel(minutes),
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isSelected
                          ? Colors.white
                          : AppTheme.textPrimaryColor(context),
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
