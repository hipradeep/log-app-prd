import 'package:flutter/material.dart';

import '../controllers/udhar_controller.dart';
import '../models/contact.dart';
import '../theme/app_theme.dart';
import '../utils/format_utils.dart';
import 'app_spacers.dart';
import 'app_toast.dart';
import 'glass_modal_sheet.dart';

class AddUdharEntrySheet extends StatefulWidget {
  final UdharController controller;
  final Contact contact;

  const AddUdharEntrySheet({
    super.key,
    required this.controller,
    required this.contact,
  });

  static Future<bool> show(
    BuildContext context, {
    required UdharController controller,
    required Contact contact,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddUdharEntrySheet(
        controller: controller,
        contact: contact,
      ),
    );
    return result ?? false;
  }

  @override
  State<AddUdharEntrySheet> createState() => _AddUdharEntrySheetState();
}

class _AddUdharEntrySheetState extends State<AddUdharEntrySheet> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  String _direction = 'give';
  DateTime? _dueDate;
  bool _isSaving = false;
  String? _amountError;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: now,
      lastDate: DateTime(now.year + 10),
    );
    if (picked == null || !mounted) return;
    setState(() => _dueDate = picked);
  }

  Future<void> _save() async {
    final amount = double.tryParse(
      _amountController.text.trim().replaceAll(',', ''),
    );
    if (amount == null || amount <= 0) {
      setState(() => _amountError = 'Enter an amount greater than zero');
      return;
    }
    setState(() {
      _amountError = null;
      _isSaving = true;
    });

    try {
      await widget.controller.addEntry(
        contactId: widget.contact.id,
        direction: _direction,
        amount: amount,
        dueDate: _dueDate,
        notes: _noteController.text,
      );
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: _direction == 'give'
            ? 'Lending entry added'
            : 'Borrowing entry added',
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AppToast.show(
        context: context,
        message: 'Could not add entry: $error',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassModalSheet(
      title: 'New udhar entry',
      subtitle: 'Track money given to or taken from ${widget.contact.name}.',
      isScrollable: true,
      children: [
        Row(
          children: [
            Expanded(
              child: _DirectionButton(
                label: 'You gave',
                icon: Icons.call_made_rounded,
                color: AppTheme.successColor,
                selected: _direction == 'give',
                onTap: () => setState(() => _direction = 'give'),
              ),
            ),
            const HGapSm(),
            Expanded(
              child: _DirectionButton(
                label: 'You took',
                icon: Icons.call_received_rounded,
                color: AppTheme.errorColor,
                selected: _direction == 'take',
                onTap: () => setState(() => _direction = 'take'),
              ),
            ),
          ],
        ),
        const VGapMd(),
        TextField(
          controller: _amountController,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: 'Amount',
            prefixText: '₹ ',
            errorText: _amountError,
          ),
        ),
        const VGapMd(),
        InkWell(
          onTap: _pickDueDate,
          borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppTheme.subtleFillColor(context),
              borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
              border: Border.all(color: AppTheme.borderColor(context)),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.event_outlined,
                  size: 18,
                  color: AppTheme.textSecondaryColor(context),
                ),
                const HGapSm(),
                Expanded(
                  child: Text(
                    _dueDate == null
                        ? 'No due date'
                        : 'Due ${AppFormat.mediumDate(_dueDate!)}',
                    style: AppTheme.bodyMedium.copyWith(
                      color: _dueDate == null
                          ? AppTheme.textSecondaryColor(context)
                          : AppTheme.textPrimaryColor(context),
                    ),
                  ),
                ),
                if (_dueDate != null)
                  GestureDetector(
                    onTap: () => setState(() => _dueDate = null),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppTheme.textMutedColor(context),
                    ),
                  )
                else
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppTheme.textMutedColor(context),
                  ),
              ],
            ),
          ),
        ),
        const VGapMd(),
        TextField(
          controller: _noteController,
          maxLines: 2,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Note',
            hintText: 'Optional details',
          ),
        ),
        const VGapLg(),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: _isSaving ? null : _save,
            icon: _isSaving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_rounded, size: 18),
            label: const Text('Add entry'),
          ),
        ),
      ],
    );
  }
}

class _DirectionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _DirectionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.smallBorderRadius),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.14)
              : AppTheme.subtleFillColor(context),
          borderRadius: BorderRadius.circular(AppTheme.smallBorderRadius),
          border: Border.all(
            color: selected ? color.withValues(alpha: 0.5) : AppTheme.borderColor(context),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: selected ? color : AppTheme.textSecondaryColor(context)),
            const HGapXs(),
            Text(
              label,
              style: AppTheme.bodySmall.copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? color : AppTheme.textSecondaryColor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
