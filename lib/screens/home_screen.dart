import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/session_helper.dart';
import '../models/transaction_model.dart';
import '../providers/auth_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/recurring_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/month_selector_bar.dart';
import '../widgets/summary_card.dart';
import '../widgets/transaction_details_sheet.dart';
import '../widgets/transaction_tile.dart';
import 'add_edit_transaction_screen.dart';
import 'budget_screen.dart';
import 'categories_screen.dart';
import 'debts_screen.dart';
import 'profile_screen.dart';
import 'recurring_screen.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int>? onNavigateTab;

  const HomeScreen({super.key, this.onNavigateTab});

  void _openAddTransaction(BuildContext context, TransactionType type) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AddEditTransactionScreen(initialType: type),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final currency = themeProvider.currency;
    final transProvider = context.watch<TransactionProvider>();
    final budgetProvider = context.watch<BudgetProvider>();

    final totalBalance = transProvider.getBalance();
    final monthIncome = transProvider.getMonthlyIncome();
    final monthExpense = transProvider.getMonthlyExpense();
    final monthTransactions =
        transProvider.getTransactionsForMonth(transProvider.selectedMonth);

    final budgetRatio = budgetProvider.usageRatio(monthExpense);
    final budgetPercent = budgetProvider.usagePercent(monthExpense);
    final budgetColor = budgetProvider.isExceeded(monthExpense)
        ? AppTheme.expenseColor
        : (budgetProvider.isNearLimit(monthExpense)
            ? AppTheme.warningColor
            : AppTheme.primaryColor);

    final headerBg =
        theme.appBarTheme.backgroundColor ?? theme.colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('icon/logo.png', width: 34, cacheWidth: 68),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.appName,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    l10n.greeting(auth.userName),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (auth.isCloudUser && auth.isCloudConfigured)
            IconButton(
              tooltip: l10n.syncNow,
              icon: themeProvider.isSyncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_sync_outlined),
              onPressed: themeProvider.isSyncing
                  ? null
                  : () async {
                      final ok = await SessionHelper.syncWithCloud(context);
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          backgroundColor: ok
                              ? AppTheme.incomeColor
                              : AppTheme.expenseColor,
                          content: Text(
                            ok
                                ? l10n.syncedSuccessfully
                                : (themeProvider.lastSyncError ??
                                    'Sync failed'),
                          ),
                        ),
                      );
                    },
            ),
          IconButton(
            tooltip: l10n.profileTitle,
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await context
              .read<RecurringProvider>()
              .processDueRules(context.read<TransactionProvider>());
          if (!context.mounted) return;
          if (auth.isCloudUser && auth.isCloudConfigured) {
            await SessionHelper.syncWithCloud(context);
          }
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // -------- بطاقة الرصيد الإجمالي --------
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              decoration: BoxDecoration(
                color: headerBg,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    l10n.totalBalance,
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      CurrencyFormatter.format(
                        totalBalance,
                        currency,
                        useFullName: true,
                        isArabic: l10n.isArabic,
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MonthSelectorBar(
                    selectedMonth: transProvider.selectedMonth,
                    onPrevious: transProvider.previousMonth,
                    onNext: transProvider.nextMonth,
                    onResetToCurrent: () =>
                        transProvider.setSelectedMonth(DateTime.now()),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: SummaryCard(
                          title: l10n.monthIncome,
                          amountText:
                              CurrencyFormatter.formatNumber(monthIncome),
                          currencyLabel:
                              currency.localizedSymbol(l10n.isArabic),
                          color: AppTheme.incomeColor,
                          icon: Icons.arrow_downward_rounded,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SummaryCard(
                          title: l10n.monthExpense,
                          amountText:
                              CurrencyFormatter.formatNumber(monthExpense),
                          currencyLabel:
                              currency.localizedSymbol(l10n.isArabic),
                          color: AppTheme.expenseColor,
                          icon: Icons.arrow_upward_rounded,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SummaryCard(
                    title: l10n.monthlyBudget,
                    amountText: budgetProvider.hasBudget
                        ? CurrencyFormatter.formatNumber(
                            budgetProvider.monthlyBudget,
                          )
                        : l10n.notSet,
                    currencyLabel: budgetProvider.hasBudget
                        ? currency.localizedSymbol(l10n.isArabic)
                        : '',
                    color: budgetColor,
                    icon: Icons.savings_outlined,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const BudgetScreen()),
                      );
                    },
                    footer: budgetProvider.hasBudget
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: budgetRatio,
                                  minHeight: 8,
                                  backgroundColor: theme
                                      .colorScheme.surfaceContainerHighest,
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(budgetColor),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    l10n.consumedPercent(
                                      budgetPercent.toStringAsFixed(0),
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: budgetColor,
                                    ),
                                  ),
                                  Text(
                                    l10n.remainingLabel(
                                      CurrencyFormatter.format(
                                        budgetProvider.monthlyBudget -
                                            monthExpense,
                                        currency,
                                        isArabic: l10n.isArabic,
                                      ),
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          )
                        : Text(
                            l10n.tapToSetBudget,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.quickActions,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _QuickActionTile(
                        icon: Icons.remove_circle_outline,
                        label: l10n.expense,
                        color: AppTheme.expenseColor,
                        onTap: () => _openAddTransaction(
                          context,
                          TransactionType.expense,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _QuickActionTile(
                        icon: Icons.add_circle_outline,
                        label: l10n.income,
                        color: AppTheme.incomeColor,
                        onTap: () => _openAddTransaction(
                          context,
                          TransactionType.income,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _QuickActionTile(
                        icon: Icons.savings_outlined,
                        label: l10n.budget,
                        color: AppTheme.primaryColor,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const BudgetScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      _QuickActionTile(
                        icon: Icons.category_outlined,
                        label: l10n.categories,
                        color: AppTheme.warningColor,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CategoriesScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _QuickActionTile(
                        icon: Icons.handshake_outlined,
                        label: l10n.debtsTitle,
                        color: const Color(0xFF7B1FA2),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const DebtsScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                      _QuickActionTile(
                        icon: Icons.repeat_rounded,
                        label: l10n.recurringTitle,
                        color: const Color(0xFF1565C0),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const RecurringScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        l10n.recentTransactions,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (monthTransactions.isNotEmpty)
                        TextButton(
                          onPressed: () => onNavigateTab?.call(1),
                          child: Text(l10n.viewAll),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (monthTransactions.isEmpty)
                    EmptyStateWidget(
                      icon: Icons.receipt_long_outlined,
                      title: l10n.noTransactionsMonth,
                      subtitle: l10n.noTransactionsMonthSub,
                      actionLabel: l10n.addExpense,
                      onAction: () => _openAddTransaction(
                        context,
                        TransactionType.expense,
                      ),
                    )
                  else
                    ...monthTransactions.take(5).map(
                          (tx) => TransactionTile(
                            transaction: tx,
                            onTap: () =>
                                TransactionDetailsSheet.show(context, tx),
                            onLongPress: () =>
                                TransactionDetailsSheet.confirmAndDelete(
                              context,
                              tx,
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
