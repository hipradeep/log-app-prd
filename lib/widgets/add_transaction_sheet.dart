import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:log/core/core_ui.dart';
import 'package:log/core/core_services.dart';
import '../models/budget.dart';
import '../screens/manage_labels_screen.dart';
import '../services/budget_service.dart';

/// Tag definition for expense categories
class _ExpenseTag {
  final String label;
  final IconData icon;
  final Color color;

  const _ExpenseTag(this.label, this.icon, this.color);
}

IconData _getIconDataByName(String name) {
  final mapped = HourLogLabelConfig.iconMap[name];
  if (mapped != null) return mapped;
  switch (name) {
    case 'flight_rounded': return Icons.flight_rounded;
    case 'fastfood_rounded': return Icons.fastfood_rounded;
    case 'restaurant_rounded': return Icons.restaurant_rounded;
    case 'local_bar_rounded': return Icons.local_bar_rounded;
    case 'local_cafe_rounded': return Icons.local_cafe_rounded;
    case 'local_grocery_store_rounded': return Icons.local_grocery_store_rounded;
    case 'storefront_rounded': return Icons.storefront_rounded;
    case 'shopping_bag_rounded': return Icons.shopping_bag_rounded;
    case 'receipt_long_rounded': return Icons.receipt_long_rounded;
    case 'dinner_dining_rounded': return Icons.dinner_dining_rounded;
    case 'local_gas_station_rounded': return Icons.local_gas_station_rounded;
    case 'medical_services_rounded': return Icons.medical_services_rounded;
    case 'medication_rounded': return Icons.medication_rounded;
    case 'favorite_rounded': return Icons.favorite_rounded;
    case 'compare_arrows_rounded': return Icons.compare_arrows_rounded;
    case 'call_received_rounded': return Icons.call_received_rounded;
    case 'school_rounded': return Icons.school_rounded;
    case 'sports_esports_rounded': return Icons.sports_esports_rounded;
    case 'pets_rounded': return Icons.pets_rounded;
    case 'home_rounded': return Icons.home_rounded;
    case 'directions_car_rounded': return Icons.directions_car_rounded;
    default: return Icons.more_horiz_rounded;
  }
}

class AddTransactionSheet extends StatefulWidget {
  final String? budgetId;
  final String? categoryName;
  final Future<void> Function(String tag, String description, double amount, DateTime date, String paymentMethod)? onAddTransaction;
  final Transaction? existingTransaction;
  final List<Budget>? budgets;

  const AddTransactionSheet({
    super.key,
    this.budgetId,
    this.categoryName,
    this.onAddTransaction,
    this.existingTransaction,
    this.budgets,
  });

  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  final BudgetService _budgetService = BudgetService();
  final CacheService _cacheService = CacheService();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final FocusNode _descFocus = FocusNode();
  final FocusNode _amountFocus = FocusNode();
  final DraggableScrollableController _sheetController = DraggableScrollableController();
  
  late String _selectedBudgetId;
  late DateTime _selectedDate;
  bool _isSaving = false;
  bool _isDeleting = false;
  bool _isExpense = true;
  int? _selectedTagIndex;

  List<_ExpenseTag> _expenseTags = [];
  bool _isLoadingTags = true;
  List<Budget> _availableBudgets = [];
  bool _isLoadingBudgets = false;
  String? _selectedCategoryName;

  String _selectedPaymentMethod = 'PNB';
  List<String> _paymentMethods = ['PNB'];
  Map<String, Color> _paymentMethodColors = const {};
  Map<String, String> _paymentMethodIconNames = const {};
  bool _isLoadingPaymentMethods = true;

  @override
  void initState() {
    super.initState();
    _selectedBudgetId = widget.budgetId ?? '';
    _selectedCategoryName = widget.categoryName;
    
    final tx = widget.existingTransaction;
    if (tx != null) {
      _descController.text = tx.description;
      if (tx.amount.abs() % 1 == 0) {
        _amountController.text = tx.amount.abs().toStringAsFixed(0);
      } else {
        _amountController.text = tx.amount.abs().toStringAsFixed(2);
      }
      _selectedDate = tx.expenseDate;
      _isExpense = tx.amount >= 0;
      _selectedPaymentMethod = tx.paymentMethod;
    } else {
      _selectedDate = DateTime.now();
      _isExpense = true;
      _selectedPaymentMethod = 'PNB';
    }

    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    if (widget.budgets != null) {
      _availableBudgets = _filterActiveBudgets(widget.budgets!);
      _updateSelectedBudgetAndCategory();
    } else if (widget.budgetId == null || widget.budgetId!.isEmpty) {
      _isLoadingBudgets = true;
    }

    final tagsFuture = _cacheService.getExpenseCategories().catchError((_) => <Map<String, dynamic>>[]);
    final modesFuture = _cacheService.getPaymentModes().catchError((_) => <Map<String, dynamic>>[]);
    final budgetsFuture = (widget.budgets == null && (widget.budgetId == null || widget.budgetId!.isEmpty))
        ? _budgetService.getBudgetsStream().first.catchError((_) => <Budget>[])
        : Future.value(<Budget>[]);

    final results = await Future.wait([tagsFuture, modesFuture, budgetsFuture]);
    if (!mounted) return;

    final rawTags = List<Map<String, dynamic>>.from(results[0] as List);
    rawTags.sort((a, b) => (b['count'] as int? ?? 0).compareTo(a['count'] as int? ?? 0));
    final tags = rawTags
        .map((item) => _ExpenseTag(
              item['label'] as String,
              _getIconDataByName(item['icon'] as String),
              Color(item['color'] as int),
            ))
        .toList();

    final rawModes = List<Map<String, dynamic>>.from(results[1] as List);
    rawModes.sort((a, b) => (b['count'] as int? ?? 0).compareTo(a['count'] as int? ?? 0));
    final modes = rawModes.map((item) => item['label'] as String).toList();
    final modeColors = <String, Color>{
      for (final item in rawModes)
        if (item['label'] is String && item['color'] is int)
          item['label'] as String: Color(item['color'] as int),
    };
    final modeIconNames = <String, String>{
      for (final item in rawModes)
        if (item['label'] is String &&
            item['icon'] is String &&
            (item['icon'] as String).isNotEmpty)
          item['label'] as String: item['icon'] as String,
    };

    final fetchedBudgets = results[2] as List<Budget>;

    setState(() {
      _expenseTags = tags;
      _isLoadingTags = false;
      _initializeSelectedTag();

      _paymentMethods = modes;
      _paymentMethodColors = modeColors;
      _paymentMethodIconNames = modeIconNames;
      _isLoadingPaymentMethods = false;
      if (widget.existingTransaction == null && modes.isNotEmpty) {
        _selectedPaymentMethod = modes.contains('PNB') ? 'PNB' : modes.first;
      }

      if (widget.budgets == null && (widget.budgetId == null || widget.budgetId!.isEmpty)) {
        _availableBudgets = _filterActiveBudgets(fetchedBudgets);
        _isLoadingBudgets = false;
        _updateSelectedBudgetAndCategory();
      }
    });
  }

  // ignore: unused_element
  void _loadPaymentMethods() async {
    try {
      final list = await _cacheService.getPaymentModes();
      list.sort((a, b) => (b['count'] as int? ?? 0).compareTo(a['count'] as int? ?? 0));
      final modes = list.map((item) => item['label'] as String).toList();
      final modeColors = <String, Color>{
        for (final item in list)
          if (item['label'] is String && item['color'] is int)
            item['label'] as String: Color(item['color'] as int),
      };
      final modeIconNames = <String, String>{
        for (final item in list)
          if (item['label'] is String &&
              item['icon'] is String &&
              (item['icon'] as String).isNotEmpty)
            item['label'] as String: item['icon'] as String,
      };
      if (mounted) {
        setState(() {
          _paymentMethods = modes;
          _paymentMethodColors = modeColors;
          _paymentMethodIconNames = modeIconNames;
          _isLoadingPaymentMethods = false;
          if (widget.existingTransaction == null && modes.isNotEmpty) {
            _selectedPaymentMethod = modes.contains('PNB') ? 'PNB' : modes.first;
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingPaymentMethods = false;
        });
      }
    }
  }

  List<Budget> _filterActiveBudgets(List<Budget> list) {
    if (widget.existingTransaction != null) {
      return list;
    }
    return list.where((b) => b.isActive && !b.isPeriodOver).toList();
  }

  // ignore: unused_element
  void _initBudgets() async {
    if (widget.budgets != null) {
      setState(() {
        _availableBudgets = _filterActiveBudgets(widget.budgets!);
        _updateSelectedBudgetAndCategory();
      });
    } else if (widget.budgetId == null || widget.budgetId!.isEmpty) {
      setState(() {
        _isLoadingBudgets = true;
      });
      try {
        final budgetsList = await _budgetService.getBudgetsStream().first;
        if (mounted) {
          setState(() {
            _availableBudgets = _filterActiveBudgets(budgetsList);
            _isLoadingBudgets = false;
            _updateSelectedBudgetAndCategory();
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _isLoadingBudgets = false;
          });
        }
      }
    }
  }

  void _updateSelectedBudgetAndCategory() {
    if (_availableBudgets.isNotEmpty) {
      final hasMatch = _availableBudgets.any((b) => b.id == _selectedBudgetId);
      if (_selectedBudgetId.isEmpty || !hasMatch) {
        final active = _availableBudgets.first;
        _selectedBudgetId = active.id;
        _selectedCategoryName = active.categoryName;
      } else {
        final matching = _availableBudgets.firstWhere((b) => b.id == _selectedBudgetId);
        _selectedCategoryName = matching.categoryName;
      }
    } else if (widget.existingTransaction == null) {
      _selectedBudgetId = '';
      _selectedCategoryName = null;
    }
  }

  Future<void> _loadExpenseTags() async {
    final list = await _cacheService.getExpenseCategories();
    // Sort by count descending
    list.sort((a, b) => (b['count'] as int? ?? 0).compareTo(a['count'] as int? ?? 0));
    
    final tags = list.map((item) {
      return _ExpenseTag(
        item['label'] as String,
        _getIconDataByName(item['icon'] as String),
        Color(item['color'] as int),
      );
    }).toList();

    if (mounted) {
      setState(() {
        _expenseTags = tags;
        _isLoadingTags = false;
        _initializeSelectedTag();
      });
    }
  }

  void _initializeSelectedTag() {
    final tx = widget.existingTransaction;
    if (tx != null && _expenseTags.isNotEmpty) {
      final tagLower = tx.tag.toLowerCase().trim();
      for (int i = 0; i < _expenseTags.length; i++) {
        if (_expenseTags[i].label.toLowerCase() == tagLower) {
          _selectedTagIndex = i;
          break;
        }
      }
      _selectedTagIndex ??= _expenseTags.indexWhere((t) => t.label.toLowerCase() == 'other');
      if (_selectedTagIndex == -1) _selectedTagIndex = 0;
    } else {
      _selectedTagIndex = 0;
    }
  }

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    _descFocus.dispose();
    _amountFocus.dispose();
    _sheetController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountController.text) ?? 0.0;
    final customDesc = _descController.text.trim();

    if (_selectedBudgetId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select or create a budget category first'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    final selectedBudget = _availableBudgets.where((b) => b.id == _selectedBudgetId).firstOrNull;
    if (selectedBudget != null && (selectedBudget.isPeriodOver || !selectedBudget.isActive)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            !selectedBudget.isActive
                ? 'This budget is completed. Please switch to or create an active budget.'
                : 'This budget period is over. Please switch to or create a new budget.',
          ),
          backgroundColor: AppTheme.warningColor,
        ),
      );
      return;
    }
    if (_selectedTagIndex == null || _expenseTags.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an expense tag'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid amount'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    final tag = _expenseTags[_selectedTagIndex!];
    final finalAmount = _isExpense ? amount : -amount;

    setState(() => _isSaving = true);
    try {
      if (widget.existingTransaction != null) {
        final updatedExpense = Transaction(
          id: widget.existingTransaction!.id,
          budgetId: _selectedBudgetId,
          tag: tag.label,
          description: customDesc,
          amount: finalAmount,
          entryDate: widget.existingTransaction!.entryDate,
          expenseDate: _selectedDate,
          isValidated: true,
          rawBody: widget.existingTransaction!.rawBody,
          paymentMethod: _selectedPaymentMethod,
        );

        if (_selectedBudgetId != widget.budgetId) {
          await _budgetService.moveTransaction(
            destBudgetId: _selectedBudgetId,
            transaction: updatedExpense,
          );
        } else {
          await _budgetService.updateTransaction(updatedExpense);
        }

        await _cacheService.incrementCategoryCount(tag.label);
        await _cacheService.incrementPaymentModeCount(_selectedPaymentMethod);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Transaction validated successfully'),
              backgroundColor: AppTheme.successColor,
            ),
          );
          Navigator.pop(context);
        }
      } else {
        if (widget.onAddTransaction != null) {
          await widget.onAddTransaction!(tag.label, customDesc, finalAmount, _selectedDate, _selectedPaymentMethod);
        } else {
          await _budgetService.addTransaction(
            _selectedBudgetId,
            tag.label,
            customDesc,
            finalAmount,
            timestamp: _selectedDate,
            paymentMethod: _selectedPaymentMethod,
          );
        }
        
        await _cacheService.incrementCategoryCount(tag.label);
        await _cacheService.incrementPaymentModeCount(_selectedPaymentMethod);

        if (mounted) {
          Navigator.pop(context);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving transaction: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _delete() async {
    if (widget.existingTransaction == null) return;
    setState(() => _isDeleting = true);
    try {
      await _budgetService.deleteTransaction(widget.existingTransaction!.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Transaction deleted/ignored'),
            backgroundColor: AppTheme.successColor,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete: $e'),
            backgroundColor: AppTheme.errorColor,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  void _onDateChanged(DateTime date) {
    _selectedDate = DateTime(
      date.year,
      date.month,
      date.day,
      _selectedDate.hour,
      _selectedDate.minute,
    );
  }

  void _onTagSelected(int index) {
    _selectedTagIndex = index;
  }

  void _onExpenseTypeChanged(bool isExpense) {
    _isExpense = isExpense;
  }

  void _handleBudgetChanged(String? val) {
    if (val != null) {
      setState(() {
        _selectedBudgetId = val;
        if (_availableBudgets.isNotEmpty) {
          final matching = _availableBudgets.firstWhere((b) => b.id == val, orElse: () => _availableBudgets.first);
          _selectedCategoryName = matching.categoryName;
        }
      });
    }
  }

  void _handleClose() => Navigator.pop(context);

  String? _validateDescription(String? val) => null;

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.existingTransaction != null
                    ? (widget.existingTransaction!.isValidated
                        ? 'Edit Transaction'
                        : 'Validate Auto-Transaction')
                    : 'Log Expense',
                style: AppTheme.headingMedium.copyWith(fontSize: 20),
              ),
              const SizedBox(height: 4),
              if (_isLoadingBudgets)
                SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryColor),
                )
              else if (_availableBudgets.isNotEmpty)
                Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.primaryColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedBudgetId,
                      isDense: true,
                      borderRadius: BorderRadius.circular(14),
                      dropdownColor: AppTheme.surface(context),
                      icon: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: AppTheme.primaryColor,
                        size: 18,
                      ),
                      selectedItemBuilder: (context) => _availableBudgets.map((b) {
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 14,
                              color: AppTheme.primaryColor,
                            ),
                            const HGapXs(),
                            Text(
                              b.name,
                              style: AppTheme.bodyMedium.copyWith(
                                color: AppTheme.primaryColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                      items: _availableBudgets.map((b) {
                        final isSelected = b.id == _selectedBudgetId;
                        return DropdownMenuItem<String>(
                          value: b.id,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
                                size: 15,
                                color: isSelected
                                    ? AppTheme.primaryColor
                                    : AppTheme.textSecondaryColor(context),
                              ),
                              const HGapSm(),
                              Text(
                                b.name,
                                style: AppTheme.bodyMedium.copyWith(
                                  color: isSelected
                                      ? AppTheme.primaryColor
                                      : AppTheme.textPrimaryColor(context),
                                  fontSize: 13,
                                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                      onChanged: _handleBudgetChanged,
                    ),
                  ),
                )
              else
                Text(
                  'Category: ${widget.categoryName ?? _selectedCategoryName ?? ''}',
                  style: AppTheme.bodyMedium.copyWith(color: AppTheme.textSecondaryColor(context)),
                ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.subtleFillColor(context),
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.borderColor(context)),
          ),
          child: IconButton(
            onPressed: _handleClose,
            icon: Icon(Icons.close_rounded, color: AppTheme.textSecondaryColor(context), size: 20),
          ),
        ),
      ],
    );
  }

  Future<void> _openManageCategories() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ManageLabelsScreen(initialTab: 1),
      ),
    );
    await _loadExpenseTags();
  }

  Widget _buildAmountInput() {
    return AppTitleInput(
      controller: _amountController,
      focusNode: _amountFocus,
      label: 'Amount (₹)',
      hintText: 'e.g. 250.00',
      icon: Icons.currency_rupee_rounded,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      trailing: _DebitCreditToggle(
        isDebit: _isExpense,
        onChanged: _onExpenseTypeChanged,
      ),
    );
  }

  Widget _buildDescriptionInput() {
    return AppTitleInput(
      controller: _descController,
      focusNode: _descFocus,
      label: 'Description',
      hintText: 'Add a note (optional)',
      icon: Icons.description_outlined,
      validator: _validateDescription,
    );
  }

  IconData _getPaymentMethodIcon(String name) {
    final lower = name.toLowerCase();
    if (lower == 'cash') {
      return Icons.payments_rounded;
    } else if (lower.contains('cc') || lower.contains('card')) {
      return Icons.credit_card_rounded;
    } else if (lower.contains('wallet')) {
      return Icons.account_balance_wallet_rounded;
    } else {
      return Icons.account_balance_rounded;
    }
  }

  Widget _buildPaymentMethodInput() {
    if (_isLoadingPaymentMethods) {
      return const SizedBox.shrink();
    }
    
    final currentSelected = _paymentMethods.contains(_selectedPaymentMethod)
        ? _selectedPaymentMethod
        : (_paymentMethods.isNotEmpty ? _paymentMethods.first : 'PNB');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Payment Method',
          style: AppTheme.headingSmall.copyWith(
            color: AppTheme.textSecondaryColor(context),
            fontSize: 15,
          ),
        ),
        const VGapSm(),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: _paymentMethods.map((method) {
              final isSelected = currentSelected == method;
              final modeColor = _paymentMethodColors[method] ?? AppTheme.primaryColor;
              final iconName = _paymentMethodIconNames[method];
              final iconColor =
                  isSelected ? modeColor : modeColor.withValues(alpha: 0.75);
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: iconName != null
                      ? HourLogLabelConfig.buildSymbol(
                          iconName,
                          size: 14,
                          color: iconColor,
                        )
                      : Icon(
                          _getPaymentMethodIcon(method),
                          size: 14,
                          color: iconColor,
                        ),
                  label: Text(method),
                  selected: isSelected,
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _selectedPaymentMethod = method;
                      });
                    }
                  },
                  selectedColor: modeColor.withValues(alpha: 0.16),
                  backgroundColor: modeColor.withValues(alpha: 0.06),
                  side: BorderSide(
                    color: isSelected
                        ? modeColor
                        : modeColor.withValues(alpha: 0.25),
                    width: 1.2,
                  ),
                  labelStyle: TextStyle(
                    color: isSelected
                        ? modeColor
                        : AppTheme.textSecondaryColor(context),
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  ),
                  showCheckmark: false,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    if (widget.existingTransaction != null) {
      return AppActionButtons(
        primaryLabel: widget.existingTransaction!.isValidated
            ? 'Save Changes'
            : 'Validate Transaction',
        onPrimaryPressed: _submit,
        isPrimaryLoading: _isSaving,
        primaryColor: AppTheme.successColor,
        secondaryLabel: 'Ignore',
        onSecondaryPressed: _delete,
        isSecondaryLoading: _isDeleting,
        height: 50,
      );
    } else {
      return AppActionButtons(
        primaryLabel: 'Log Expense',
        onPrimaryPressed: _submit,
        isPrimaryLoading: _isSaving,
        primaryColor: AppTheme.primaryColor,
        height: 50,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        controller: _sheetController,
        initialChildSize: 0.65,
        minChildSize: 0.35,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: AppTheme.background(context).withValues(alpha: 0.95),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              border: Border.all(color: AppTheme.borderColor(context), width: 1),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.shadowColor(context),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              child: Column(
                  children: [
                    const VGapSm(),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.borderColor(context),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const VGapSm(),
                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        children: [
                          _buildHeader(),
                          if (widget.existingTransaction?.rawBody != null) ...[
                            const VGapSm(),
                            _RawBodyCard(rawText: widget.existingTransaction!.rawBody!),
                          ],
                          const VGapMd(),
                          Text(
                            'Select Date',
                            style: AppTheme.bodySmall.copyWith(
                              color: AppTheme.textSecondaryColor(context),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const VGapSm(),
                          _DateSelector(
                            initialDate: _selectedDate,
                            onDateChanged: _onDateChanged,
                          ),
                          const VGapLg(),
                          Text(
                            'What was it for?',
                            style: AppTheme.headingSmall.copyWith(
                              color: AppTheme.textSecondaryColor(context),
                              fontSize: 15,
                            ),
                          ),
                          const VGapMd(),
                          if (_isLoadingTags)
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: CircularProgressIndicator(color: AppTheme.primaryColor),
                              ),
                            )
                          else
                            _TagSelector(
                              tags: _expenseTags,
                              initialSelectedIndex: _selectedTagIndex,
                              onTagSelected: _onTagSelected,
                              onManageTap: _openManageCategories,
                            ),
                          const VGapLg(),
                          _buildAmountInput(),
                          const VGapLg(),
                          _buildDescriptionInput(),
                          const VGapLg(),
                          _buildPaymentMethodInput(),
                          const VGapLg(),
                          _buildActionButtons(),
                          const VGapXl(),
                        ],
                      ),
                    ),
                  ],
                ),
            ),
          );
        },
      ),
    );
  }
}

class _RawBodyCard extends StatelessWidget {
  final String rawText;

  const _RawBodyCard({required this.rawText});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.warningColor.withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: AppTheme.warningColor, size: 14),
              const SizedBox(width: 6),
              Text(
                'Auto-Intercepted Notification Body',
                style: AppTheme.bodySmall.copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.warningColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            rawText,
            style: AppTheme.bodyMedium.copyWith(
              fontSize: 11,
              color: AppTheme.textSecondaryColor(context),
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _TagSelector extends StatefulWidget {
  final List<_ExpenseTag> tags;
  final int? initialSelectedIndex;
  final ValueChanged<int> onTagSelected;
  final VoidCallback? onManageTap;

  const _TagSelector({
    required this.tags,
    required this.initialSelectedIndex,
    required this.onTagSelected,
    this.onManageTap,
  });

  @override
  State<_TagSelector> createState() => _TagSelectorState();
}

class _TagSelectorState extends State<_TagSelector> {
  int? _selectedIndex;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialSelectedIndex;
  }

  @override
  void didUpdateWidget(covariant _TagSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSelectedIndex != oldWidget.initialSelectedIndex) {
      setState(() {
        _selectedIndex = widget.initialSelectedIndex;
      });
    }
  }

  void _handleTagTap(int index) {
    setState(() {
      _selectedIndex = index;
    });
    widget.onTagSelected(index);
  }

  double _measureBeveledChipWidth(String label, TextDirection textDirection) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: AppTheme.bodyMedium.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      maxLines: 1,
      textDirection: textDirection,
    )..layout();
    // 12 left + 16 icon + 4 gap + text + 12 right + 2 border buffer
    return 46 + painter.width;
  }

  List<int> _computeTwoRowIndices(
    double maxWidth,
    TextDirection textDirection,
  ) {
    if (widget.tags.isEmpty) return const [];
    const spacing = 8.0;
    final moreWidth = _measureBeveledChipWidth('more', textDirection);
    final manageWidth = _measureBeveledChipWidth('Manage', textDirection);

    // First check if all tags + Manage fit in 2 rows without a 'more' chip.
    int row = 1;
    double used = 0;
    bool allFit = true;
    for (int i = 0; i < widget.tags.length; i++) {
      final w = _measureBeveledChipWidth(widget.tags[i].label, textDirection);
      final needed = used == 0 ? w : spacing + w;
      if (used + needed <= maxWidth) {
        used += needed;
      } else if (row == 1) {
        row = 2;
        used = w;
      } else {
        allFit = false;
        break;
      }
    }
    if (allFit) {
      if (row == 1) {
        if (used + spacing + manageWidth <= maxWidth ||
            manageWidth <= maxWidth) {
          return List<int>.generate(widget.tags.length, (i) => i);
        }
      } else if (used + spacing + manageWidth <= maxWidth) {
        return List<int>.generate(widget.tags.length, (i) => i);
      }
    }

    // Reserve space for 'more' chip at the end of row 2.
    row = 1;
    used = 0;
    final visible = <int>[];
    for (int i = 0; i < widget.tags.length; i++) {
      final w = _measureBeveledChipWidth(widget.tags[i].label, textDirection);
      final needed = used == 0 ? w : spacing + w;
      if (row == 1) {
        if (used + needed <= maxWidth) {
          used += needed;
          visible.add(i);
        } else {
          row = 2;
          if (w + spacing + moreWidth <= maxWidth) {
            used = w;
            visible.add(i);
          } else {
            break;
          }
        }
      } else {
        if (used + needed + spacing + moreWidth <= maxWidth) {
          used += needed;
          visible.add(i);
        } else {
          break;
        }
      }
    }

    final sel = _selectedIndex;
    if (sel != null &&
        sel >= 0 &&
        sel < widget.tags.length &&
        !visible.contains(sel) &&
        visible.isNotEmpty) {
      visible[visible.length - 1] = sel;
    }
    return visible;
  }

  Future<void> _openAllCategoriesSheet() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (sheetContext, scrollController) {
          final borderColor = AppTheme.borderColor(sheetContext);
          return Container(
            decoration: BoxDecoration(
              color: AppTheme.surface(sheetContext),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: borderColor),
            ),
            child: SingleChildScrollView(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.paddingOf(sheetContext).bottom + 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: borderColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const VGapMd(),
                  Center(
                    child: Text(
                      'Select Category',
                      style: AppTheme.headingSmall
                          .copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const VGapLg(),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ...List.generate(widget.tags.length, (index) {
                        final tag = widget.tags[index];
                        return _buildBeveledChip(
                          sheetContext,
                          label: tag.label,
                          icon: tag.icon,
                          color: tag.color,
                          isSelected: _selectedIndex == index,
                          onTap: () => Navigator.pop(sheetContext, index),
                        );
                      }),
                      if (widget.onManageTap != null)
                        _buildBeveledChip(
                          sheetContext,
                          label: 'Manage',
                          icon: Icons.tune_rounded,
                          color: AppTheme.textSecondaryColor(sheetContext),
                          isSelected: false,
                          onTap: () {
                            Navigator.pop(sheetContext);
                            widget.onManageTap!();
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      _handleTagTap(picked);
    }
  }

  Widget _buildBeveledChip(
    BuildContext context, {
    required String label,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: ShapeDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.16)
              : AppTheme.subtleFillColor(context),
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(7),
            side: isSelected
                ? BorderSide(
                    color: color.withValues(alpha: 0.35),
                    width: 1,
                  )
                : BorderSide.none,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected ? color : color.withValues(alpha: 0.75),
            ),
            const HGapXs(),
            Text(
              label,
              style: AppTheme.bodyMedium.copyWith(
                color: isSelected
                    ? AppTheme.textPrimaryColor(context)
                    : AppTheme.textSecondaryColor(context),
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final visibleIndices = _computeTwoRowIndices(
          constraints.maxWidth,
          Directionality.of(context),
        );
        final showMore = visibleIndices.length < widget.tags.length;

        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ...visibleIndices.map((index) {
              final tag = widget.tags[index];
              return _buildBeveledChip(
                context,
                label: tag.label,
                icon: tag.icon,
                color: tag.color,
                isSelected: _selectedIndex == index,
                onTap: () => _handleTagTap(index),
              );
            }),
            if (showMore)
              _buildBeveledChip(
                context,
                label: 'more',
                icon: Icons.keyboard_arrow_down_rounded,
                color: AppTheme.textSecondaryColor(context),
                isSelected: false,
                onTap: _openAllCategoriesSheet,
              )
            else if (widget.onManageTap != null)
              _buildBeveledChip(
                context,
                label: 'Manage',
                icon: Icons.tune_rounded,
                color: AppTheme.textSecondaryColor(context),
                isSelected: false,
                onTap: widget.onManageTap!,
              ),
          ],
        );
      },
    );
  }
}

class _DateSelector extends StatefulWidget {
  final DateTime initialDate;
  final ValueChanged<DateTime> onDateChanged;

  const _DateSelector({
    required this.initialDate,
    required this.onDateChanged,
  });

  @override
  State<_DateSelector> createState() => _DateSelectorState();
}

class _DateSelectorState extends State<_DateSelector> {
  static final DateFormat _calendarFormatter = DateFormat('MMM d');
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.initialDate;
  }

  @override
  void didUpdateWidget(covariant _DateSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialDate != oldWidget.initialDate) {
      setState(() {
        _selectedDate = widget.initialDate;
      });
    }
  }

  void _handleDateSelection(DateTime date) {
    setState(() {
      _selectedDate = date;
    });
    widget.onDateChanged(date);
  }

  Future<void> _pickCustomDate() async {
    final today = DateTime.now();
    final firstDate = today.subtract(const Duration(days: 30));
    final lastDate = today.add(const Duration(days: 7));

    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (context, child) {
        final theme = Theme.of(context);
        return Theme(
          data: theme.copyWith(
            colorScheme: theme.colorScheme.copyWith(
              primary: AppTheme.primaryColor,
              surface: AppTheme.surface(context),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      _handleDateSelection(picked);
    }
  }

  bool _isSameDay(DateTime d1, DateTime d2) {
    return d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;
  }

  void _onTodayTap(DateTime today) => _handleDateSelection(today);
  void _onYesterdayTap(DateTime yesterday) => _handleDateSelection(yesterday);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final isToday = _isSameDay(_selectedDate, today);
    final isYesterday = _isSameDay(_selectedDate, yesterday);
    final isCustom = !isToday && !isYesterday;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildCalendarIconButton(isCustom),
          const HGapSm(),
          _buildDateChip('Today', today, isToday, () => _onTodayTap(today)),
          const HGapSm(),
          _buildDateChip('Yesterday', yesterday, isYesterday, () => _onYesterdayTap(yesterday)),
          const HGapSm(),
          _TimePickerButton(
            selectedDate: _selectedDate,
            onTimeChanged: (newDateTime) {
              setState(() {
                _selectedDate = newDateTime;
              });
              widget.onDateChanged(newDateTime);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildDateChip(String label, DateTime date, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected 
              ? AppTheme.primaryColor 
              : AppTheme.subtleFillColor(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected 
                ? AppTheme.primaryColor 
                : AppTheme.borderColor(context),
          ),
        ),
        child: Text(
          label,
          style: AppTheme.bodyMedium.copyWith(
            color: isSelected
                ? AppTheme.selectedChipTextColor(context)
                : AppTheme.textSecondaryColor(context),
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarIconButton(bool isCustom) {
    final label = isCustom ? _calendarFormatter.format(_selectedDate) : null;

    return GestureDetector(
      onTap: _pickCustomDate,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isCustom 
              ? AppTheme.primaryColor 
              : AppTheme.subtleFillColor(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isCustom 
                ? AppTheme.primaryColor 
                : AppTheme.borderColor(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_month_rounded, 
              size: 14, 
              color: isCustom ? AppTheme.selectedChipTextColor(context) : AppTheme.textSecondaryColor(context),
            ),
            if (label != null) ...[
              const SizedBox(width: 4),
              Text(
                label,
                style: AppTheme.bodyMedium.copyWith(
                  color: isCustom
                      ? AppTheme.selectedChipTextColor(context)
                      : AppTheme.textSecondaryColor(context),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TimePickerButton extends StatelessWidget {
  static final DateFormat _timeFormatter = DateFormat('h:mm a');
  final DateTime selectedDate;
  final ValueChanged<DateTime> onTimeChanged;

  const _TimePickerButton({
    required this.selectedDate,
    required this.onTimeChanged,
  });

  Future<void> _pickTime(BuildContext context) async {
    final timeOfDay = TimeOfDay.fromDateTime(selectedDate);
    final picked = await showTimePicker(
      context: context,
      initialTime: timeOfDay,
      builder: (context, child) {
        final theme = Theme.of(context);
        return Theme(
          data: theme.copyWith(
            colorScheme: theme.colorScheme.copyWith(
              primary: AppTheme.primaryColor,
              surface: AppTheme.surface(context),
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      final newDateTime = DateTime(
        selectedDate.year,
        selectedDate.month,
        selectedDate.day,
        picked.hour,
        picked.minute,
      );
      onTimeChanged(newDateTime);
    }
  }

  @override
  Widget build(BuildContext context) {
    final formattedTime = _timeFormatter.format(selectedDate);

    return GestureDetector(
      onTap: () => _pickTime(context),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.subtleFillColor(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: AppTheme.borderColor(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.access_time_rounded,
              size: 14,
              color: AppTheme.primaryAccentColor(context),
            ),
            const SizedBox(width: 4),
            Text(
              formattedTime,
              style: AppTheme.bodyMedium.copyWith(
                color: AppTheme.textPrimaryColor(context),
                fontSize: 12,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DebitCreditToggle extends StatelessWidget {
  final bool isDebit;
  final ValueChanged<bool> onChanged;

  const _DebitCreditToggle({
    required this.isDebit,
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
          _DebitCreditSegment(
            label: 'Debit',
            isSelected: isDebit,
            activeColor: AppTheme.errorColor,
            onTap: () => onChanged(true),
          ),
          _DebitCreditSegment(
            label: 'Credit',
            isSelected: !isDebit,
            activeColor: AppTheme.successColor,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}

class _DebitCreditSegment extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _DebitCreditSegment({
    required this.label,
    required this.isSelected,
    required this.activeColor,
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
          color: isSelected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: isSelected
                ? Colors.white
                : AppTheme.textSecondaryColor(context),
          ),
        ),
      ),
    );
  }
}
