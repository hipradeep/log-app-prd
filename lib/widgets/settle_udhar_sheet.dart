import 'package:flutter/material.dart';

import '../controllers/udhar_controller.dart';
import '../models/contact.dart';
import '../models/udhar_entry.dart';
import '../services/cache_service.dart';
import '../theme/app_theme.dart';
import '../utils/format_utils.dart';
import 'app_spacers.dart';
import 'app_toast.dart';
import 'glass_modal_sheet.dart';

class SettleUdharSheet extends StatefulWidget {
  final UdharController controller;
  final Contact contact;
  final UdharEntry entry;

  const SettleUdharSheet({
    super.key,
    required this.controller,
    required this.contact,
    required this.entry,
  });

  static Future<bool> show(
    BuildContext context, {
    required UdharController controller,
    required Contact contact,
    required UdharEntry entry,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SettleUdharSheet(
        controller: controller,
        contact: contact,
        entry: entry,
      ),
    );
    return result ?? false;
  }

  @override
  State<SettleUdharSheet> createState() => _SettleUdharSheetState();
}

class _SettleUdharSheetState extends State<SettleUdharSheet> {
  late final TextEditingController _amountController;
  List<String> _paymentMethods = const ['Cash'];
  String _paymentMethod = 'Cash';
  bool _isSaving = false;
  String? _amountError;

  double get _appliedAmount {
    final entered = double.tryParse(
      _amountController.text.trim().replaceAll(',', ''),
    );
    if (entered == null || entered <= 0) return 0;
    return entered.clamp(0, widget.entry.outstanding).toDouble();
  }

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: _formatAmount(widget.entry.outstanding),
    );
    _amountController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadPaymentMethods();
  }

  Future<void> _loadPaymentMethods() async {
    try {
      final modes = await CacheService().getPaymentModes();
      if (!mounted || modes.isEmpty) return;
      final labels = modes
          .map((mode) => mode['label']?.toString() ?? '')
          .where((label) => label.isNotEmpty)
          .toList();
      if (labels.isEmpty) return;
      setState(() {
        _paymentMethods = labels;
        _paymentMethod = labels.contains('Cash') ? 'Cash' : labels.first;
      });
    } catch (_) {
      // Keep the Cash fallback when the cache is unavailable.
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  String _formatAmount(double amount) {
    return amount % 1 == 0
        ? amount.toStringAsFixed(0)
        : amount.toStringAsFixed(2);
  }

  Future<void> _save() async {
    final entered = double.tryParse(
      _amountController.text.trim().replaceAll(',', ''),
    );
    if (entered == null || entered <= 0) {
      setState(() => _amountError = 'Enter an amount greater than zero');
      return;
    }
    if (entered > widget.entry.outstanding + 0.000001) {
      setState(() => _amountError = 'Amount exceeds outstanding balance');
      return;
    }

    setState(() {
      _amountError = null;
      _isSaving = true;
    });

    try {
      await widget.controller.settleEntry(
        entry: widget.entry,
        contact: widget.contact,
        amount: entered,
        paymentMethod: _paymentMethod,
      );
      try {
        await CacheService().incrementPaymentModeCount(_paymentMethod);
      } catch (_) {
        // Settlement succeeded; cache bookkeeping is non-critical.
      }
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: entered >= widget.entry.outstanding
            ? 'Settled with ${widget.contact.name}'
            : 'Partial payment recorded',
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AppToast.show(
        context: context,
        message: 'Could not settle entry: $error',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final isGiven = entry.isGiven;
    final accent = isGiven ? AppTheme.successColor : AppTheme.errorColor;

    return GlassModalSheet(
      title: 'Settle up',
      subtitle: isGiven
          ? '${widget.contact.name} owes ${AppFormat.currency(entry.outstanding)}'
          : 'You owe ${widget.contact.name} ${AppFormat.currency(entry.outstanding)}',
      isScrollable: true,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.subtleFillColor(context),
            borderRadius: BorderRadius.circular(AppTheme.smallBorderRadius),
            border: Border.all(color: AppTheme.borderColor(context)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _Summary(
                  label: 'Total',
                  value: AppFormat.currency(entry.amount),
                ),
              ),
              Expanded(
                child: _Summary(
                  label: 'Paid',
                  value: AppFormat.currency(entry.settledAmount),
                ),
              ),
              Expanded(
                child: _Summary(
                  label: 'Left',
                  value: AppFormat.currency(entry.outstanding),
                  valueColor: accent,
                ),
              ),
            ],
          ),
        ),
        const VGapLg(),
        TextField(
          controller: _amountController,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: 'Payment amount',
            prefixText: '₹ ',
            errorText: _amountError,
            suffixIcon: TextButton(
              onPressed: () {
                _amountController.text = _formatAmount(entry.outstanding);
              },
              child: const Text('Max'),
            ),
          ),
        ),
        const VGapMd(),
        Row(
          children: [
            Text(
              'Payment method',
              style: AppTheme.bodyMedium.copyWith(
                color: AppTheme.textSecondaryColor(context),
              ),
            ),
            const Spacer(),
            Text(
              AppFormat.currency(_appliedAmount),
              style: AppTheme.bodyMedium.copyWith(
                color: AppTheme.textPrimaryColor(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const VGapSm(),
        Wrap(
          spacing: AppTheme.spacingSm,
          runSpacing: AppTheme.spacingSm,
          children: _paymentMethods.map((method) {
            final selected = method == _paymentMethod;
            return ChoiceChip(
              selected: selected,
              showCheckmark: false,
              label: Text(method),
              labelStyle: TextStyle(
                fontSize: 12,
                color: selected
                    ? AppTheme.primaryColor
                    : AppTheme.textSecondaryColor(context),
              ),
              onSelected: (_) => setState(() => _paymentMethod = method),
            );
          }).toList(),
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
            label: const Text('Record settlement'),
          ),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _Summary({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTheme.bodySmall.copyWith(
            color: AppTheme.textMutedColor(context),
            fontSize: 11,
          ),
        ),
        const VGapXs(),
        Text(
          value,
          style: AppTheme.bodyMedium.copyWith(
            fontWeight: FontWeight.w600,
            color: valueColor ?? AppTheme.textPrimaryColor(context),
          ),
        ),
      ],
    );
  }
}
