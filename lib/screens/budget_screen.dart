import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/validators.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import '../widgets/month_selector_bar.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  final _formKey = GlobalKey<FormState>();
  final _budgetController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final current = context.read<BudgetProvider>().monthlyBudget;
    if (current > 0) {
      _budgetController.text =
          CurrencyFormatter.formatNumber(current).replaceAll(',', '');
    }
  }

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _saveOverallBudget() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final parsed = CurrencyFormatter.parseAmount(_budgetController.text);
    if (parsed == null || parsed <= 0) return;

    await context.read<BudgetProvider>().updateBudget(parsed);
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.incomeColor,
        content: Text(context.l10n.budgetUpdatedSuccess),
      ),
    );
  }

  Future<void> _editCategoryBudget(
    String categoryName,
    double currentLimit,
  ) async {
    final result = await showDialog<double>(
      context: context,
      builder: (_) => _CategoryLimitDialog(
        categoryName: categoryName,
        initialLimit: currentLimit,
      ),
    );
    if (result == null || !mounted) return;
    await context
        .read<BudgetProvider>()
        .setCategoryBudget(categoryName, result);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final currency = context.watch<ThemeProvider>().currency;
    final budgetProvider = context.watch<BudgetProvider>();
    final transProvider = context.watch<TransactionProvider>();
    final categoryProvider = context.watch<CategoryProvider>();

    final month = transProvider.selectedMonth;
    final monthlyExpense = transProvider.getMonthlyExpense(month);
    final spendingByCat = transProvider.getExpenseByCategory(month);

    final budget = budgetProvider.monthlyBudget;
    final remaining = budget - monthlyExpense;
    final ratio = budgetProvider.usageRatio(monthlyExpense);
    final percent = budgetProvider.usagePercent(monthlyExpense);

    final progressColor = budgetProvider.isExceeded(monthlyExpense)
        ? AppTheme.expenseColor
        : (budgetProvider.isNearLimit(monthlyExpense)
            ? AppTheme.warningColor
            : AppTheme.incomeColor);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.monthlyBudget),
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
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.primaryColor.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    l10n.setMonthlyBudgetLabel,
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      budgetProvider.hasBudget
                          ? CurrencyFormatter.format(
                              budget,
                              currency,
                              useFullName: true,
                              isArabic: l10n.isArabic,
                            )
                          : l10n.notSetYet,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (!budgetProvider.hasBudget)
              Card(
                color: AppTheme.warningColor.withValues(alpha: 0.12),
                child: ListTile(
                  leading: const Icon(
                    Icons.info_outline,
                    color: AppTheme.warningColor,
                  ),
                  title: Text(l10n.noBudgetBannerTitle),
                  subtitle: Text(l10n.noBudgetBannerSub),
                ),
              )
            else ...[
              if (budgetProvider.isExceeded(monthlyExpense))
                _AlertBanner(
                  color: AppTheme.expenseColor,
                  icon: Icons.warning_amber_rounded,
                  message: l10n.budgetExceededAlert(
                    (percent - 100).toStringAsFixed(0),
                  ),
                )
              else if (budgetProvider.isNearLimit(monthlyExpense))
                _AlertBanner(
                  color: AppTheme.warningColor,
                  icon: Icons.notifications_active_outlined,
                  message: l10n.budgetNearAlert(percent.toStringAsFixed(0)),
                ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10n.usageRatioLabel,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  Text(
                    '${percent.toStringAsFixed(1)}%',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: progressColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 16,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _InfoBox(
                      label: l10n.spentThisMonth,
                      value: CurrencyFormatter.format(
                        monthlyExpense,
                        currency,
                        isArabic: l10n.isArabic,
                      ),
                      color: AppTheme.expenseColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _InfoBox(
                      label: remaining >= 0 ? l10n.remaining : l10n.exceeded,
                      value: CurrencyFormatter.format(
                        remaining.abs(),
                        currency,
                        isArabic: l10n.isArabic,
                      ),
                      color: remaining >= 0
                          ? AppTheme.incomeColor
                          : AppTheme.expenseColor,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 22),
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.updateOverallBudget,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    label:
                        '${l10n.monthlyBudget} (${currency.localizedFullName(l10n.isArabic)})',
                    controller: _budgetController,
                    hint: l10n.isArabic ? 'مثال: 50000' : 'e.g. 50000',
                    prefixIcon: Icons.savings_outlined,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: (v) =>
                        AppValidators.validateAmount(v, isArabic: l10n.isArabic),
                  ),
                  const SizedBox(height: 14),
                  CustomButton(
                    text: l10n.saveBudget,
                    icon: Icons.check,
                    onPressed: _saveOverallBudget,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Text(
              l10n.categoryBudgetsTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.categoryBudgetsSub,
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            ...categoryProvider.expenseCategories.map((cat) {
              final spent = spendingByCat[cat.name] ?? 0;
              final limit = budgetProvider.categoryLimits[cat.name] ?? 0;
              final catRatio =
                  budgetProvider.budget.categoryUsageRatio(cat.name, spent);
              final catExceeded = limit > 0 && spent >= limit;

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: cat.color.withValues(alpha: 0.14),
                            child: Icon(cat.icon, color: cat.color, size: 18),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.localizeCategoryName(cat.name),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  limit > 0
                                      ? l10n.spentOfLimit(
                                          CurrencyFormatter.format(
                                            spent,
                                            currency,
                                            isArabic: l10n.isArabic,
                                          ),
                                          CurrencyFormatter.format(
                                            limit,
                                            currency,
                                            isArabic: l10n.isArabic,
                                          ),
                                        )
                                      : l10n.spentNoLimit(
                                          CurrencyFormatter.format(
                                            spent,
                                            currency,
                                            isArabic: l10n.isArabic,
                                          ),
                                        ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: catExceeded
                                        ? AppTheme.expenseColor
                                        : theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                _editCategoryBudget(cat.name, limit),
                            child: Text(limit > 0 ? l10n.edit : l10n.setLimit),
                          ),
                        ],
                      ),
                      if (limit > 0) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: LinearProgressIndicator(
                            value: catRatio,
                            minHeight: 7,
                            backgroundColor:
                                theme.colorScheme.surfaceContainerHighest,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              catExceeded
                                  ? AppTheme.expenseColor
                                  : (catRatio >= 0.8
                                      ? AppTheme.warningColor
                                      : cat.color),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _AlertBanner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String message;

  const _AlertBanner({
    required this.color,
    required this.icon,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _InfoBox({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(label, style: TextStyle(color: color, fontSize: 12)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryLimitDialog extends StatefulWidget {
  final String categoryName;
  final double initialLimit;

  const _CategoryLimitDialog({
    required this.categoryName,
    required this.initialLimit,
  });

  @override
  State<_CategoryLimitDialog> createState() => _CategoryLimitDialogState();
}

class _CategoryLimitDialogState extends State<_CategoryLimitDialog> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    if (widget.initialLimit > 0) {
      _controller.text = CurrencyFormatter.formatNumber(widget.initialLimit)
          .replaceAll(',', '');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(
        l10n.categoryLimitTitle(l10n.localizeCategoryName(widget.categoryName)),
      ),
      content: Form(
        key: _formKey,
        child: CustomTextField(
          label: l10n.monthlyLimitZeroClear,
          controller: _controller,
          hint: '0',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: (v) => AppValidators.validateAmount(
            v,
            allowZero: true,
            isArabic: l10n.isArabic,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final val = CurrencyFormatter.parseAmount(_controller.text) ?? 0;
            Navigator.pop(context, val);
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
