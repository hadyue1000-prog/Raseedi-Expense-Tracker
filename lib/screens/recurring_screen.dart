import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import '../core/utils/validators.dart';
import '../models/recurring_rule.dart';
import '../models/transaction_model.dart';
import '../providers/category_provider.dart';
import '../providers/recurring_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/empty_state_widget.dart';

/// شاشة إدارة العمليات المتكررة التلقائية (الراتب، الإيجار، الإنترنت، الاشتراكات).
class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  Future<void> _openForm(BuildContext context, {RecurringRule? existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _RecurringFormSheet(existing: existing),
    );
  }

  String _freqLabel(AppLocalizations l10n, RecurringFrequency f) => switch (f) {
        RecurringFrequency.daily => l10n.freqDaily,
        RecurringFrequency.weekly => l10n.freqWeekly,
        RecurringFrequency.monthly => l10n.freqMonthly,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final currency = context.watch<ThemeProvider>().currency;
    final recProvider = context.watch<RecurringProvider>();
    final rules = recProvider.rules;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.recurringTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add),
        label: Text(l10n.addRecurring),
      ),
      body: rules.isEmpty
          ? EmptyStateWidget(
              icon: Icons.repeat_rounded,
              title: l10n.noRecurringYet,
              subtitle: l10n.noRecurringSub,
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
              itemCount: rules.length,
              itemBuilder: (context, index) {
                final rule = rules[index];
                final isIncome = rule.type == TransactionType.income;
                final accent = isIncome
                    ? AppTheme.incomeColor
                    : AppTheme.expenseColor;

                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: accent.withValues(alpha: 0.14),
                              child: Icon(
                                Icons.repeat_rounded,
                                color: accent,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    rule.title,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                  Text(
                                    '${l10n.localizeCategoryName(rule.category)} • ${_freqLabel(l10n, rule.frequency)}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              CurrencyFormatter.formatSigned(
                                rule.amount,
                                currency,
                                isIncome: isIncome,
                                isArabic: l10n.isArabic,
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              Icons.schedule_outlined,
                              size: 15,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${l10n.nextDueDateLabel}: ${DateFormatter.formatShortDate(rule.nextDueDate, isArabic: l10n.isArabic)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const Spacer(),
                            Switch(
                              value: rule.isActive,
                              onChanged: (_) => recProvider.toggleActive(rule.id),
                            ),
                          ],
                        ),
                        const Divider(height: 14),
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: () async {
                                await recProvider.runRuleNow(
                                  rule.id,
                                  context.read<TransactionProvider>(),
                                );
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: AppTheme.incomeColor,
                                    content: Text(l10n.ruleExecuted),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.play_arrow_rounded, size: 18),
                              label: Text(l10n.runNow),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: l10n.edit,
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () => _openForm(context, existing: rule),
                            ),
                            IconButton(
                              tooltip: l10n.delete,
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: AppTheme.expenseColor,
                              ),
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (dialogCtx) => AlertDialog(
                                    title: Text(l10n.delete),
                                    content: Text(l10n.deleteRecurringConfirm),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogCtx, false),
                                        child: Text(l10n.cancel),
                                      ),
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppTheme.expenseColor,
                                        ),
                                        onPressed: () =>
                                            Navigator.pop(dialogCtx, true),
                                        child: Text(l10n.delete),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok == true) {
                                  await recProvider.deleteRule(rule.id);
                                }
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
  }
}

class _RecurringFormSheet extends StatefulWidget {
  final RecurringRule? existing;

  const _RecurringFormSheet({this.existing});

  @override
  State<_RecurringFormSheet> createState() => _RecurringFormSheetState();
}

class _RecurringFormSheetState extends State<_RecurringFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late TransactionType _type;
  late RecurringFrequency _frequency;
  late DateTime _nextDueDate;
  String? _category;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _titleCtrl.text = e.title;
      _amountCtrl.text =
          CurrencyFormatter.formatNumber(e.amount).replaceAll(',', '');
      _noteCtrl.text = e.note;
      _type = e.type;
      _frequency = e.frequency;
      _nextDueDate = e.nextDueDate;
      _category = e.category;
    } else {
      _type = TransactionType.expense;
      _frequency = RecurringFrequency.monthly;
      _nextDueDate = DateTime.now().add(const Duration(days: 1));
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save(String effectiveCategory) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amount = CurrencyFormatter.parseAmount(_amountCtrl.text);
    if (amount == null || amount <= 0) return;

    final provider = context.read<RecurringProvider>();
    final e = widget.existing;
    if (e != null) {
      await provider.updateRule(
        e.copyWith(
          title: _titleCtrl.text.trim(),
          amount: amount,
          category: effectiveCategory,
          type: _type,
          frequency: _frequency,
          nextDueDate: _nextDueDate,
          note: _noteCtrl.text.trim(),
        ),
      );
    } else {
      await provider.addRule(
        title: _titleCtrl.text.trim(),
        amount: amount,
        category: effectiveCategory,
        type: _type,
        frequency: _frequency,
        nextDueDate: _nextDueDate,
        note: _noteCtrl.text.trim(),
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final categories = context.watch<CategoryProvider>().categoriesForType(_type);
    final catNames = categories.map((c) => c.name).toList();
    final effectiveCategory =
        (_category != null && catNames.contains(_category))
            ? _category!
            : (catNames.isNotEmpty ? catNames.first : 'أخرى');

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.existing == null
                    ? l10n.addRecurring
                    : l10n.editRecurring,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<TransactionType>(
                  segments: [
                    ButtonSegment(
                      value: TransactionType.expense,
                      label: Text(l10n.expense),
                    ),
                    ButtonSegment(
                      value: TransactionType.income,
                      label: Text(l10n.income),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) => setState(() {
                    _type = s.first;
                    _category = null;
                  }),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: l10n.isArabic ? 'اسم العملية' : 'Title',
                  hintText: l10n.isArabic
                      ? 'مثال: إيجار السكن، باقة النت، الراتب'
                      : 'e.g. Rent, Internet plan, Salary',
                  prefixIcon: const Icon(Icons.title),
                ),
                validator: (v) =>
                    AppValidators.validateName(v, isArabic: l10n.isArabic),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: l10n.amountLabel(
                    context
                        .read<ThemeProvider>()
                        .currency
                        .localizedFullName(l10n.isArabic),
                  ),
                  prefixIcon: const Icon(Icons.payments_outlined),
                ),
                validator: (v) =>
                    AppValidators.validateAmount(v, isArabic: l10n.isArabic),
              ),
              const SizedBox(height: 12),
              Text(
                l10n.frequencyLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<RecurringFrequency>(
                  segments: [
                    ButtonSegment(
                      value: RecurringFrequency.daily,
                      label: Text(l10n.freqDaily),
                    ),
                    ButtonSegment(
                      value: RecurringFrequency.weekly,
                      label: Text(l10n.freqWeekly),
                    ),
                    ButtonSegment(
                      value: RecurringFrequency.monthly,
                      label: Text(l10n.freqMonthly),
                    ),
                  ],
                  selected: {_frequency},
                  onSelectionChanged: (s) =>
                      setState(() => _frequency = s.first),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: categories.map((c) {
                  final sel = c.name == effectiveCategory;
                  return ChoiceChip(
                    selected: sel,
                    label: Text(l10n.localizeCategoryName(c.name)),
                    selectedColor: c.color,
                    labelStyle: TextStyle(color: sel ? Colors.white : null),
                    onSelected: (_) => setState(() => _category = c.name),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _nextDueDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
                    );
                    if (picked != null && mounted) {
                      setState(() => _nextDueDate = picked);
                    }
                  },
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(
                    '${l10n.nextDueDateLabel}: ${DateFormatter.formatShortDate(_nextDueDate, isArabic: l10n.isArabic)}',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => _save(effectiveCategory),
                  child: Text(l10n.save),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
