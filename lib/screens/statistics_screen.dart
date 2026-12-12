import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/currency_formatter.dart';
import '../models/transaction_model.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/month_selector_bar.dart';
import '../widgets/spending_charts.dart';

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key});

  static const List<Color> _fallbackPalette = [
    Color(0xFF2F8F83),
    Color(0xFFFF9800),
    Color(0xFF2196F3),
    Color(0xFF9C27B0),
    Color(0xFFE91E63),
    Color(0xFF795548),
    Color(0xFF607D8B),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final currency = context.watch<ThemeProvider>().currency;
    final transProvider = context.watch<TransactionProvider>();
    final budgetProvider = context.watch<BudgetProvider>();
    final categoryProvider = context.watch<CategoryProvider>();

    final month = transProvider.selectedMonth;
    final monthIncome = transProvider.getMonthlyIncome(month);
    final monthExpense = transProvider.getMonthlyExpense(month);
    final monthNet = transProvider.getMonthlyNet(month);
    final dailyAvg = transProvider.getMonthlyDailyAverageExpense(month);
    final biggest = transProvider.getBiggestExpense(month);
    final incomeCount = transProvider.getMonthlyIncomeCount(month);
    final expenseCount = transProvider.getMonthlyExpenseCount(month);

    final byCategory = transProvider.getExpenseByCategory(month);
    final slices = <ChartSlice>[];
    int colorIndex = 0;
    for (final entry in byCategory.entries) {
      final cat =
          categoryProvider.findByName(entry.key, TransactionType.expense);
      slices.add(
        ChartSlice(
          label: l10n.localizeCategoryName(entry.key),
          value: entry.value,
          color: cat?.color ??
              _fallbackPalette[colorIndex % _fallbackPalette.length],
        ),
      );
      colorIndex++;
    }

    final last6Months = transProvider.getLastMonthsComparison(
      count: 6,
      anchorMonth: month,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.statisticsTitle),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            MonthSelectorBar(
              selectedMonth: month,
              onPrevious: transProvider.previousMonth,
              onNext: transProvider.nextMonth,
              onResetToCurrent: () =>
                  transProvider.setSelectedMonth(DateTime.now()),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _KpiCard(
                    title: l10n.monthNet,
                    value: CurrencyFormatter.format(
                      monthNet,
                      currency,
                      isArabic: l10n.isArabic,
                    ),
                    icon: Icons.account_balance_wallet_outlined,
                    color: monthNet >= 0
                        ? AppTheme.incomeColor
                        : AppTheme.expenseColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _KpiCard(
                    title: l10n.dailyAvgExpense,
                    value: CurrencyFormatter.format(
                      dailyAvg,
                      currency,
                      isArabic: l10n.isArabic,
                    ),
                    icon: Icons.today_outlined,
                    color: AppTheme.warningColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _KpiCard(
                    title: l10n.biggestExpense,
                    value: biggest > 0
                        ? CurrencyFormatter.format(
                            biggest,
                            currency,
                            isArabic: l10n.isArabic,
                          )
                        : l10n.none,
                    icon: Icons.trending_up,
                    color: AppTheme.expenseColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _KpiCard(
                    title: l10n.monthlyBudget,
                    value: budgetProvider.hasBudget
                        ? CurrencyFormatter.format(
                            budgetProvider.monthlyBudget,
                            currency,
                            isArabic: l10n.isArabic,
                          )
                        : l10n.notSet,
                    icon: Icons.savings_outlined,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _CountBadge(
                    label: l10n.incomeCountLabel,
                    count: incomeCount,
                    color: AppTheme.incomeColor,
                    icon: Icons.add_circle_outline,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _CountBadge(
                    label: l10n.expenseCountLabel,
                    count: expenseCount,
                    color: AppTheme.expenseColor,
                    icon: Icons.remove_circle_outline,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _CountBadge(
                    label: l10n.totalLabel,
                    count: incomeCount + expenseCount,
                    color: theme.colorScheme.primary,
                    icon: Icons.receipt_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.spendingByCategory,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (slices.isEmpty)
                      EmptyStateWidget(
                        icon: Icons.pie_chart_outline,
                        title: l10n.noExpensesMonth,
                        subtitle: l10n.noExpensesMonthSub,
                      )
                    else
                      CategoryDonutChart(slices: slices, currency: currency),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.sixMonthComparison,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.monthSummaryLine(
                        CurrencyFormatter.format(
                          monthIncome,
                          currency,
                          isArabic: l10n.isArabic,
                        ),
                        CurrencyFormatter.format(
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
                    const SizedBox(height: 14),
                    MonthlyComparisonBarChart(summaries: last6Months),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _KpiCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;

  const _CountBadge({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 4),
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
