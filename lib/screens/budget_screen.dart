import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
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
      const SnackBar(
        backgroundColor: AppTheme.incomeColor,
        content: Text('تم تحديث الميزانية الشهرية بنجاح'),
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
        title: const Text('الميزانية الشهرية'),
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

            // -------- بطاقة الميزانية الكلية --------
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
                    'الميزانية الشهرية المحددة',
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
                            )
                          : 'لم تُحدد بعد',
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

            // -------- شريط التقدم والتنبيهات (خالي تماماً من NaN) --------
            if (!budgetProvider.hasBudget)
              Card(
                color: AppTheme.warningColor.withValues(alpha: 0.12),
                child: const ListTile(
                  leading: Icon(
                    Icons.info_outline,
                    color: AppTheme.warningColor,
                  ),
                  title: Text('لم تقم بتحديد ميزانية شهرية بعد'),
                  subtitle: Text(
                    'أدخل مبلغ ميزانيتك بالأسفل لمتابعة نسبة استهلاكك وتنبيهاتك.',
                  ),
                ),
              )
            else ...[
              if (budgetProvider.isExceeded(monthlyExpense))
                _AlertBanner(
                  color: AppTheme.expenseColor,
                  icon: Icons.warning_amber_rounded,
                  message:
                      'تجاوزت ميزانيتك هذا الشهر بنسبة ${(percent - 100).toStringAsFixed(0)}%!',
                )
              else if (budgetProvider.isNearLimit(monthlyExpense))
                _AlertBanner(
                  color: AppTheme.warningColor,
                  icon: Icons.notifications_active_outlined,
                  message:
                      'تنبيه: استهلكت ${percent.toStringAsFixed(0)}% من ميزانيتك الشهرية.',
                ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'نسبة الاستهلاك',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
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
                      label: 'المُنفَق هذا الشهر',
                      value: CurrencyFormatter.format(monthlyExpense, currency),
                      color: AppTheme.expenseColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _InfoBox(
                      label: remaining >= 0 ? 'المتبقي' : 'التجاوز',
                      value: CurrencyFormatter.format(
                        remaining.abs(),
                        currency,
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

            // -------- نموذج تحديث الميزانية الكلية --------
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'تحديث الميزانية الكلية',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  CustomTextField(
                    label: 'الميزانية الشهرية (${currency.fullName})',
                    controller: _budgetController,
                    hint: 'مثال: 50000',
                    prefixIcon: Icons.savings_outlined,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    validator: AppValidators.validateAmount,
                  ),
                  const SizedBox(height: 14),
                  CustomButton(
                    text: 'حفظ الميزانية',
                    icon: Icons.check,
                    onPressed: _saveOverallBudget,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            // -------- ميزانيات فرعية لكل تصنيف --------
            Text(
              'ميزانية لكل تصنيف (اختياري)',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'اضبط حداً شهرياً خاصاً لكل فئة للتحكم الدقيق في الصرف.',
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
                                  cat.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  limit > 0
                                      ? 'صُرف ${CurrencyFormatter.format(spent, currency)} من ${CurrencyFormatter.format(limit, currency)}'
                                      : 'صُرف ${CurrencyFormatter.format(spent, currency)} (بدون حد)',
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
                            child: Text(limit > 0 ? 'تعديل' : 'ضبط حد'),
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
    return AlertDialog(
      title: Text('حد تصنيف «${widget.categoryName}»'),
      content: Form(
        key: _formKey,
        child: CustomTextField(
          label: 'الحد الشهري (أدخل 0 لإلغاء الحد)',
          controller: _controller,
          hint: '0',
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: (v) => AppValidators.validateAmount(v, allowZero: true),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            final val = CurrencyFormatter.parseAmount(_controller.text) ?? 0;
            Navigator.pop(context, val);
          },
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
