import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import 'app_spacers.dart';

class PauseActivitySheet extends StatefulWidget {
  const PauseActivitySheet({super.key});

  /// Shows the pause activity bottom sheet.
  /// Returns `(confirmed: true, resumeAt: DateTime?)` when confirmed, or `null` if dismissed.
  static Future<({bool confirmed, DateTime? resumeAt})?> show(BuildContext context) {
    return showModalBottomSheet<({bool confirmed, DateTime? resumeAt})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PauseActivitySheet(),
    );
  }

  @override
  State<PauseActivitySheet> createState() => _PauseActivitySheetState();
}

class _PauseActivitySheetState extends State<PauseActivitySheet> {
  static final DateFormat _dateFormat = DateFormat('MMM d, yyyy');
  DateTime? _selectedResumeDate;

  Future<void> _pickResumeDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedResumeDate ?? today.add(const Duration(days: 1)),
      firstDate: today.add(const Duration(days: 1)),
      lastDate: today.add(const Duration(days: 365 * 3)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedResumeDate = picked);
    }
  }

  void _clearDate() => setState(() => _selectedResumeDate = null);

  void _confirmPause() {
    Navigator.pop(context, (confirmed: true, resumeAt: _selectedResumeDate));
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.borderColor(context);

    return Container(
      padding: EdgeInsets.fromLTRB(
        24,
        20,
        24,
        MediaQuery.paddingOf(context).bottom + 20,
      ),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const VGapMd(),
          Text(
            'Pause Activity',
            style: AppTheme.headingSmall.copyWith(fontSize: 20),
          ),
          const VGapXs(),
          Text(
            'Optionally select a date to auto-resume. If left empty, you can resume it manually anytime.',
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.textSecondaryColor(context),
            ),
          ),
          const VGapMd(),
          InkWell(
            onTap: _pickResumeDate,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.subtleFillColor(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today_rounded,
                    size: 18,
                    color: AppTheme.primaryAccentColor(context),
                  ),
                  const HGapSm(),
                  Expanded(
                    child: Text(
                      _selectedResumeDate != null
                          ? 'Auto-resume on ${_dateFormat.format(_selectedResumeDate!)}'
                          : 'Select auto-resume date (optional)',
                      style: TextStyle(
                        color: _selectedResumeDate != null
                            ? AppTheme.textPrimaryColor(context)
                            : AppTheme.textSecondaryColor(context),
                        fontSize: 13.5,
                        fontWeight: _selectedResumeDate != null
                            ? FontWeight.w600
                            : FontWeight.normal,
                      ),
                    ),
                  ),
                  if (_selectedResumeDate != null)
                    GestureDetector(
                      onTap: _clearDate,
                      child: Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppTheme.textSecondaryColor(context),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const VGapLg(),
          ElevatedButton(
            onPressed: _confirmPause,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.warningColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: const Text('Pause Activity'),
          ),
        ],
      ),
    );
  }
}
