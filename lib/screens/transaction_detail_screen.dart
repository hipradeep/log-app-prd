import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:log/core/core_ui.dart';
import '../models/budget.dart';
import '../services/budget_service.dart';
import '../widgets/add_transaction_sheet.dart';

class TransactionDetailScreen extends StatelessWidget {
  static final DateFormat _fullDateFormat = DateFormat('EEE, d MMM yyyy · h:mm a');

  final Budget budget;
  final Transaction transaction;

  const TransactionDetailScreen({
    super.key,
    required this.budget,
    required this.transaction,
  });

  void _editTransaction(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTransactionSheet(
        budgetId: budget.id,
        categoryName: budget.categoryName,
        existingTransaction: transaction,
      ),
    );
  }

  Future<void> _deleteTransaction(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface(dialogContext),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Delete Transaction',
          style: TextStyle(color: AppTheme.textPrimaryColor(dialogContext)),
        ),
        content: Text(
          'Are you sure you want to delete this transaction?',
          style: TextStyle(color: AppTheme.textSecondaryColor(dialogContext)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete', style: TextStyle(color: AppTheme.errorColor)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await BudgetService().deleteTransaction(transaction.id);
      if (context.mounted) {
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isGain = transaction.amount < 0;
    final amountColor = isGain ? AppTheme.successColor : AppTheme.errorColor;
    final amountText = '${isGain ? '+' : '-'}₹${transaction.amount.abs().toStringAsFixed(2)}';

    return FullScreenPage(
      title: 'Transaction Details',
      showBackButton: true,
      isScrollable: true,
      actions: [
        IconButton(
          icon: Icon(Icons.edit_outlined, color: AppTheme.textPrimaryColor(context), size: 20),
          tooltip: 'Edit',
          onPressed: () => _editTransaction(context),
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline_rounded, color: AppTheme.errorColor, size: 20),
          tooltip: 'Delete',
          onPressed: () => _deleteTransaction(context),
        ),
      ],
      children: [
        const VGapMd(),
        Text(
          isGain ? 'Credit' : 'Debit',
          style: AppTheme.bodySmall.copyWith(
            color: amountColor,
            fontWeight: FontWeight.w600,
          ),
        ),
        const VGapXs(),
        Text(
          amountText,
          style: AppTheme.headingMedium.copyWith(
            color: amountColor,
            fontSize: 28,
            fontWeight: FontWeight.bold,
          ),
        ),
        const VGapLg(),
        Divider(height: 1, color: AppTheme.borderColor(context)),
        const VGapMd(),
        _DetailRow(label: 'Budget', value: budget.name),
        const VGapMd(),
        _DetailRow(label: 'Tag', value: transaction.tag.isNotEmpty ? transaction.tag : '—'),
        const VGapMd(),
        _DetailRow(
          label: 'Description',
          value: transaction.description.isNotEmpty ? transaction.description : '—',
        ),
        const VGapMd(),
        _DetailRow(label: 'Payment Method', value: transaction.paymentMethod),
        const VGapMd(),
        _DetailRow(label: 'Date', value: _fullDateFormat.format(transaction.expenseDate)),
        const VGapMd(),
        _DetailRow(
          label: 'Status',
          value: transaction.isValidated ? 'Validated' : 'Pending',
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTheme.bodySmall.copyWith(
            color: AppTheme.textSecondaryColor(context),
          ),
        ),
        const HGapMd(),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTheme.bodyMedium.copyWith(
              color: AppTheme.textPrimaryColor(context),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}
