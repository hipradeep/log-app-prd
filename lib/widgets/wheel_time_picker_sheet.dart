import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'app_spacers.dart';

/// Reusable chip-based time picker modal sheet with AM/PM toggle,
/// 1–12 hour chips, and 10-minute step chips (00, 10, 20, 30, 40, 50).
class WheelTimePickerSheet extends StatefulWidget {
  final TimeOfDay initialTime;
  final String title;

  const WheelTimePickerSheet({
    super.key,
    required this.initialTime,
    this.title = 'Time',
  });

  static Future<TimeOfDay?> show(
    BuildContext context, {
    required TimeOfDay initialTime,
    String title = 'Time',
  }) {
    return showModalBottomSheet<TimeOfDay>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => WheelTimePickerSheet(
        initialTime: initialTime,
        title: title,
      ),
    );
  }

  @override
  State<WheelTimePickerSheet> createState() => _WheelTimePickerSheetState();
}

class _WheelTimePickerSheetState extends State<WheelTimePickerSheet> {
  static const List<int> _minuteSteps = [0, 10, 20, 30, 40, 50];

  late int _selectedHour12; // 1..12
  late int _selectedMinute; // 0..59
  late bool _isPm;
  late final ScrollController _hourScrollController;

  @override
  void initState() {
    super.initState();
    _hourScrollController = ScrollController();
    final h24 = widget.initialTime.hour;
    _isPm = h24 >= 12;
    _selectedHour12 = h24 % 12 == 0 ? 12 : h24 % 12;
    _selectedMinute = (widget.initialTime.minute ~/ 10) * 10;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelectedHour());
  }

  @override
  void dispose() {
    _hourScrollController.dispose();
    super.dispose();
  }

  void _scrollToSelectedHour() {
    if (!_hourScrollController.hasClients) return;
    final targetOffset = ((_selectedHour12 - 1) * 42.0 - 60.0)
        .clamp(0.0, _hourScrollController.position.maxScrollExtent);
    _hourScrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  void _selectNow() {
    final now = TimeOfDay.now();
    setState(() {
      _isPm = now.hour >= 12;
      _selectedHour12 = now.hour % 12 == 0 ? 12 : now.hour % 12;
      _selectedMinute = (now.minute ~/ 10) * 10;
    });
    _scrollToSelectedHour();
  }

  TimeOfDay get _currentTimeOfDay {
    final hour24 = _isPm
        ? (_selectedHour12 == 12 ? 12 : _selectedHour12 + 12)
        : (_selectedHour12 == 12 ? 0 : _selectedHour12);
    return TimeOfDay(hour: hour24, minute: _selectedMinute);
  }

  String get _formattedPreview {
    final minStr = _selectedMinute.toString().padLeft(2, '0');
    final period = _isPm ? 'PM' : 'AM';
    return '$_selectedHour12:$minStr $period';
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, safeBottom + 14),
      decoration: BoxDecoration(
        color: AppTheme.background(context).withValues(alpha: 0.97),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppTheme.borderColor(context)),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.borderColor(context),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const VGapSm(),
          // Header row: Title + Selected preview on left, [AM | PM] on right
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.title,
                    style: AppTheme.headingSmall.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const HGapSm(),
                  Text(
                    _formattedPreview,
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.primaryAccentColor(context),
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: _selectNow,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Now',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryAccentColor(context),
                        ),
                      ),
                    ),
                  ),
                  const HGapSm(),
                  _AmPmToggle(
                    isPm: _isPm,
                    onChanged: (pm) => setState(() => _isPm = pm),
                  ),
                ],
              ),
            ],
          ),
          const VGapMd(),
          Text(
            'HOUR',
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.textSecondaryColor(context),
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              fontSize: 10.5,
            ),
          ),
          const VGapXs(),
          // 1–12 Hour chips (horizontally scrollable)
          SingleChildScrollView(
            controller: _hourScrollController,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                for (int h = 1; h <= 12; h++) ...[
                  if (h > 1) const HGapXs(),
                  SizedBox(
                    width: 36,
                    child: _TimeChip(
                      label: '$h',
                      isSelected: _selectedHour12 == h,
                      onTap: () => setState(() => _selectedHour12 = h),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const VGapSm(),
          Text(
            'MINUTE',
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.textSecondaryColor(context),
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              fontSize: 10.5,
            ),
          ),
          const VGapXs(),
          // 6 Minute chips with 10m gap (00, 10, 20, 30, 40, 50)
          Row(
            children: [
              for (int i = 0; i < _minuteSteps.length; i++) ...[
                if (i > 0) const HGapXs(),
                Expanded(
                  child: _TimeChip(
                    label: _minuteSteps[i].toString().padLeft(2, '0'),
                    isSelected: _selectedMinute == _minuteSteps[i],
                    onTap: () => setState(() => _selectedMinute = _minuteSteps[i]),
                  ),
                ),
              ],
            ],
          ),
          const VGapMd(),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context, _currentTimeOfDay),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryColor,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Done',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AmPmToggle extends StatelessWidget {
  final bool isPm;
  final ValueChanged<bool> onChanged;

  const _AmPmToggle({
    required this.isPm,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.subtleFillColor(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderColor(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _AmPmSegment(
            label: 'AM',
            isSelected: !isPm,
            onTap: () => onChanged(false),
          ),
          _AmPmSegment(
            label: 'PM',
            isSelected: isPm,
            onTap: () => onChanged(true),
          ),
        ],
      ),
    );
  }
}

class _AmPmSegment extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _AmPmSegment({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isSelected ? Colors.white : AppTheme.textSecondaryColor(context),
          ),
        ),
      ),
    );
  }
}

class _TimeChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TimeChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primaryColor.withValues(alpha: 0.2)
              : AppTheme.surface(context),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? AppTheme.primaryColor : AppTheme.borderColor(context),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? AppTheme.primaryColor
                : AppTheme.textPrimaryColor(context),
          ),
        ),
      ),
    );
  }
}
