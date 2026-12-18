import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';
import 'app_spacers.dart';

class RestartActivitySheet extends StatefulWidget {
  const RestartActivitySheet({super.key});

  /// Shows the restart activity bottom sheet.
  /// Returns the selected `(startDate, endDate)` when confirmed, or `null` if dismissed.
  static Future<({DateTime startDate, DateTime? endDate})?> show(
    BuildContext context,
  ) {
    return showModalBottomSheet<({DateTime startDate, DateTime? endDate})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const RestartActivitySheet(),
    );
  }

  @override
  State<RestartActivitySheet> createState() => _RestartActivitySheetState();
}

class _RestartActivitySheetState extends State<RestartActivitySheet> {
  static final DateFormat _dateFormat = DateFormat('MMM d, yyyy');
  late DateTime _startDate;
  DateTime? _endDate;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, now.day);
  }

  Future<void> _pickStartDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today.add(const Duration(days: 365 * 3)),
    );
    if (picked != null && mounted) {
      setState(() {
        _startDate = picked;
        if (_endDate != null && _endDate!.isBefore(picked)) {
          _endDate = null;
        }
        _errorText = null;
      });
    }
  }

  Future<void> _pickEndDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final firstDate = _startDate.isAfter(today) ? _startDate : today;
    final initialDate = _endDate != null && !_endDate!.isBefore(firstDate)
        ? _endDate!
        : firstDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: today.add(const Duration(days: 365 * 3)),
    );
    if (picked != null && mounted) {
      setState(() {
        _endDate = picked;
        _errorText = null;
      });
    }
  }

  void _confirmRestart() {
    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      setState(() => _errorText = 'End date must be after the start date.');
      return;
    }
    Navigator.pop(context, (startDate: _startDate, endDate: _endDate));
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
            'Restart Activity',
            style: AppTheme.headingSmall.copyWith(fontSize: 20),
          ),
          const VGapXs(),
          Text(
            'Set when this activity starts again and optionally when it ends.',
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.textSecondaryColor(context),
            ),
          ),
          const VGapMd(),
          _buildDateRow(
            context: context,
            label: 'Start Date',
            valueText: _dateFormat.format(_startDate),
            icon: Icons.calendar_today_rounded,
            onTap: _pickStartDate,
          ),
          const VGapXs(),
          _buildDateRow(
            context: context,
            label: 'End Date',
            valueText: _endDate != null
                ? _dateFormat.format(_endDate!)
                : 'No end date (Ongoing)',
            icon: Icons.event_rounded,
            isPlaceholder: _endDate == null,
            onTap: _pickEndDate,
            onClear: _endDate != null
                ? () => setState(() => _endDate = null)
                : null,
          ),
          if (_errorText != null) ...[
            const VGapXs(),
            Text(
              _errorText!,
              style: AppTheme.bodySmall.copyWith(color: AppTheme.errorColor),
            ),
          ],
          const VGapLg(),
          ElevatedButton(
            onPressed: _confirmRestart,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.successColor,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: const Text('Restart Activity'),
          ),
        ],
      ),
    );
  }

  Widget _buildDateRow({
    required BuildContext context,
    required String label,
    required String valueText,
    required IconData icon,
    required VoidCallback onTap,
    bool isPlaceholder = false,
    VoidCallback? onClear,
  }) {
    final borderColor = AppTheme.borderColor(context);
    return InkWell(
      onTap: onTap,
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
              icon,
              size: 18,
              color: AppTheme.primaryAccentColor(context),
            ),
            const HGapSm(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.textSecondaryColor(context),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    valueText,
                    style: TextStyle(
                      color: isPlaceholder
                          ? AppTheme.textSecondaryColor(context)
                          : AppTheme.textPrimaryColor(context),
                      fontSize: 13.5,
                      fontWeight: isPlaceholder
                          ? FontWeight.normal
                          : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (onClear != null)
              GestureDetector(
                onTap: onClear,
                child: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppTheme.textSecondaryColor(context),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
