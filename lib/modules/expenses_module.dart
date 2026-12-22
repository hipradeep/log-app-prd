
import 'package:flutter/material.dart';
import 'package:log/core/core_services.dart';
import '../screens/budget_screen.dart';

export '../models/budget.dart';
export '../services/budget_service.dart';
export '../controllers/budget_controller.dart';
export '../screens/budget_screen.dart';
export '../screens/add_budget_screen.dart';
export '../screens/manage_budget_screen.dart';
export '../screens/manage_labels_screen.dart';
export '../widgets/add_transaction_sheet.dart';
export '../widgets/budget_daily_expense_graph.dart';
export '../widgets/budget_details_sheet.dart';
export '../widgets/budget_expense_graph.dart';
export '../widgets/budget_monthly_expense_graph.dart';
export '../widgets/budget_progress_bar.dart';
export '../widgets/category_breakdown_sheet.dart';
export '../widgets/expense_donut_chart.dart';
export '../widgets/transaction_filter_sheet.dart';
export '../models/contact.dart';
export '../models/udhar_entry.dart';
export '../services/udhar_service.dart';
export '../controllers/udhar_controller.dart';
export '../screens/udhar_screen.dart';
export '../screens/add_contact_screen.dart';
export '../screens/contact_detail_screen.dart';
export '../widgets/add_udhar_entry_sheet.dart';
export '../widgets/settle_udhar_sheet.dart';

class ExpensesModule implements AppModule {
  @override
  String get id => 'expenses';

  @override
  String get name => 'Budget & Expenses';

  @override
  String get description => 'Track budgets, categories, payment modes and transaction history';

  @override
  bool get isPremium => false;

  @override
  Future<void> initialize() async {
    // No specific global initialization needed as services are instantiated on-demand
  }

  @override
  Future<void> shutdown() async {
    // No global cleanup needed
  }

  @override
  Widget buildDashboardWidget(BuildContext context) {
    return const SizedBox.shrink();
  }

  @override
  List<NavigationItem> getNavigationItems(BuildContext context) {
    return [
      NavigationItem(
        icon: Icons.account_balance_wallet,
        label: 'Budget',
        route: '/budget',
        builder: (context) => const BudgetScreen(),
      ),
    ];
  }
}
