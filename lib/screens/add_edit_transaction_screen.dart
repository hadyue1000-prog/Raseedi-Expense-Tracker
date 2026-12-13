import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import '../core/utils/validators.dart';
import '../models/transaction_model.dart';
import '../providers/ai_assistant_provider.dart';
import '../providers/category_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';

/// شاشة موحّدة لإضافة أو تعديل عملية (ثنائية اللغة عربي/إنجليزي).
class AddEditTransactionScreen extends StatefulWidget {
  final TransactionType initialType;
  final TransactionModel? existingTransaction;
  final String? prefilledTitle;
  final double? prefilledAmount;
  final String? prefilledCategory;
  final String? prefilledNote;
  final DateTime? prefilledDate;

  const AddEditTransactionScreen({
    super.key,
    this.initialType = TransactionType.expense,
    this.existingTransaction,
    this.prefilledTitle,
    this.prefilledAmount,
    this.prefilledCategory,
    this.prefilledNote,
    this.prefilledDate,
  });

  bool get isEditing => existingTransaction != null;

  @override
  State<AddEditTransactionScreen> createState() =>
      _AddEditTransactionScreenState();
}

class _AddEditTransactionScreenState extends State<AddEditTransactionScreen> {
  static const _uuid = Uuid();

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  late TransactionType _type;
  late DateTime _selectedDate;
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingTransaction;
    if (existing != null) {
      _type = existing.type;
      _selectedDate = existing.date;
      _selectedCategory = existing.category;
      _titleController.text = existing.title;
      _amountController.text = CurrencyFormatter.formatNumber(existing.amount)
          .replaceAll(',', '');
      _noteController.text = existing.note;
    } else {
      _type = widget.initialType;
      _selectedDate = widget.prefilledDate ?? DateTime.now();
      _selectedCategory = widget.prefilledCategory;
      if (widget.prefilledTitle != null) {
        _titleController.text = widget.prefilledTitle!;
      }
      if (widget.prefilledAmount != null && widget.prefilledAmount! > 0) {
        _amountController.text =
            CurrencyFormatter.formatNumber(widget.prefilledAmount!)
                .replaceAll(',', '');
      }
      if (widget.prefilledNote != null) {
        _noteController.text = widget.prefilledNote!;
      }
    }
    _titleController.addListener(_onTitleChanged);
  }

  void _onTitleChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _titleController.removeListener(_onTitleChanged);
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedDate.hour,
        _selectedDate.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDate),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDate = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        picked.hour,
        picked.minute,
      );
    });
  }

  Future<void> _save(String effectiveCategory) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final l10n = context.l10n;
    final amount = CurrencyFormatter.parseAmount(_amountController.text);
    if (amount == null || amount <= 0) return;

    final rawTitle = _titleController.text.trim();
    final title = rawTitle.isNotEmpty ? rawTitle : effectiveCategory;

    final tx = TransactionModel(
      id: widget.existingTransaction?.id ?? _uuid.v4(),
      title: title,
      amount: amount,
      category: effectiveCategory,
      note: _noteController.text.trim(),
      type: _type,
      date: _selectedDate,
    );

    final transProvider = context.read<TransactionProvider>();
    final aiProvider = context.read<AiAssistantProvider>();
    if (widget.isEditing) {
      await transProvider.updateTransaction(tx);
    } else {
      await transProvider.addTransaction(tx);
    }
    await aiProvider.learnFromTransaction(tx);
    transProvider.setSelectedMonth(tx.date);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.incomeColor,
        content: Text(
          widget.isEditing
              ? l10n.transactionUpdated
              : (_type == TransactionType.income
                  ? l10n.incomeSaved
                  : l10n.expenseSaved),
        ),
      ),
    );
    if (Navigator.canPop(context)) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final currency = context.watch<ThemeProvider>().currency;
    final categoryProvider = context.watch<CategoryProvider>();
    final categories = categoryProvider.categoriesForType(_type);

    final categoryNames = categories.map((c) => c.name).toSet().toList();
    final String effectiveCategory;
    if (_selectedCategory != null && categoryNames.contains(_selectedCategory)) {
      effectiveCategory = _selectedCategory!;
    } else if (_selectedCategory != null && categoryNames.contains('أخرى')) {
      effectiveCategory = 'أخرى';
    } else {
      effectiveCategory =
          categoryNames.isNotEmpty ? categoryNames.first : 'أخرى';
    }

    final isIncome = _type == TransactionType.income;
    final accentColor =
        isIncome ? AppTheme.incomeColor : AppTheme.expenseColor;

    // اقتراح تصنيف ذكي فوري من المحرك المحلي أثناء كتابة العنوان
    String? smartSuggestion;
    final typedTitle = _titleController.text.trim();
    if (typedTitle.length >= 2) {
      final pred = context.read<AiAssistantProvider>().suggestCategory(
            typedTitle,
            type: _type,
            availableCategories: categoryNames,
          );
      if (pred.confidence >= 0.55 &&
          pred.label != effectiveCategory &&
          categoryNames.contains(pred.label)) {
        smartSuggestion = pred.label;
      }
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: accentColor,
        title: Text(
          widget.isEditing
              ? l10n.editTransaction
              : (isIncome ? l10n.addIncome : l10n.addExpense),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<TransactionType>(
                  segments: [
                    ButtonSegment(
                      value: TransactionType.expense,
                      label: Text(l10n.expense),
                      icon: const Icon(Icons.arrow_upward_rounded),
                    ),
                    ButtonSegment(
                      value: TransactionType.income,
                      label: Text(l10n.income),
                      icon: const Icon(Icons.arrow_downward_rounded),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (selection) {
                    setState(() {
                      _type = selection.first;
                      _selectedCategory = null;
                    });
                  },
                ),
              ),
              const SizedBox(height: 20),
              CustomTextField(
                label: l10n.amountLabel(
                  currency.localizedFullName(l10n.isArabic),
                ),
                controller: _amountController,
                hint: '0',
                prefixIcon: Icons.payments_outlined,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.next,
                validator: (v) =>
                    AppValidators.validateAmount(v, isArabic: l10n.isArabic),
              ),
              const SizedBox(height: 16),
              CustomTextField(
                label: l10n.transactionTitleOptional,
                controller: _titleController,
                hint: isIncome ? l10n.incomeTitleHint : l10n.expenseTitleHint,
                prefixIcon: Icons.title,
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    isIncome ? l10n.incomeSource : l10n.category,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  if (smartSuggestion != null)
                    ActionChip(
                      visualDensity: VisualDensity.compact,
                      avatar: const Icon(
                        Icons.auto_awesome,
                        size: 15,
                        color: AppTheme.primaryColor,
                      ),
                      label: Text(
                        l10n.smartSuggestionLabel(
                          l10n.localizeCategoryName(smartSuggestion),
                        ),
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () {
                        setState(() => _selectedCategory = smartSuggestion);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: categories.map((cat) {
                  final selected = cat.name == effectiveCategory;
                  return ChoiceChip(
                    selected: selected,
                    avatar: Icon(
                      cat.icon,
                      size: 18,
                      color: selected ? Colors.white : cat.color,
                    ),
                    label: Text(l10n.localizeCategoryName(cat.name)),
                    selectedColor: cat.color,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : null,
                      fontWeight:
                          selected ? FontWeight.bold : FontWeight.normal,
                    ),
                    onSelected: (_) {
                      setState(() => _selectedCategory = cat.name);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              Text(
                l10n.dateAndTime,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(
                        DateFormatter.formatShortDate(
                          _selectedDate,
                          isArabic: l10n.isArabic,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.access_time, size: 18),
                    label: Text(
                      '${_selectedDate.hour.toString().padLeft(2, '0')}:${_selectedDate.minute.toString().padLeft(2, '0')}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              CustomTextField(
                label: l10n.noteOptional,
                controller: _noteController,
                hint: l10n.noteHint,
                prefixIcon: Icons.notes_outlined,
                maxLines: 2,
              ),
              const SizedBox(height: 28),
              CustomButton(
                text: widget.isEditing
                    ? l10n.saveChanges
                    : (isIncome ? l10n.saveIncome : l10n.saveExpense),
                icon: Icons.check_circle_outline,
                color: accentColor,
                onPressed: () => _save(effectiveCategory),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
