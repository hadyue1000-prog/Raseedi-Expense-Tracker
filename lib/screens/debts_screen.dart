import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import '../core/utils/validators.dart';
import '../models/debt_model.dart';
import '../providers/debt_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/empty_state_widget.dart';

enum _DebtFilter { all, owedToMe, owedByMe, settled }

/// شاشة إدارة الديون والسلف (لـي / علـيّ) مع السداد الجزئي والكلي.
class DebtsScreen extends StatefulWidget {
  const DebtsScreen({super.key});

  @override
  State<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends State<DebtsScreen> {
  _DebtFilter _filter = _DebtFilter.all;

  List<DebtModel> _applyFilter(List<DebtModel> all) {
    return switch (_filter) {
      _DebtFilter.all => all.where((d) => !d.isSettled).toList(),
      _DebtFilter.owedToMe => all
          .where((d) => !d.isSettled && d.direction == DebtDirection.owedToMe)
          .toList(),
      _DebtFilter.owedByMe => all
          .where((d) => !d.isSettled && d.direction == DebtDirection.owedByMe)
          .toList(),
      _DebtFilter.settled => all.where((d) => d.isSettled).toList(),
    };
  }

  Future<void> _openDebtForm({DebtModel? existing}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _DebtFormSheet(existing: existing),
    );
  }

  Future<void> _openPaymentDialog(DebtModel debt) async {
    final l10n = context.l10n;
    final currency = context.read<ThemeProvider>().currency;
    final amountCtrl = TextEditingController(
      text: CurrencyFormatter.formatNumber(debt.remainingAmount)
          .replaceAll(',', ''),
    );
    bool recordAsTx = true;
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setStateDialog) => AlertDialog(
          title: Text('${l10n.recordPayment} — ${debt.personName}'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.debtRemainingLabel}: ${CurrencyFormatter.format(debt.remainingAmount, currency, isArabic: l10n.isArabic)}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: l10n.paymentAmountLabel,
                    prefixIcon: const Icon(Icons.payments_outlined),
                  ),
                  validator: (v) => AppValidators.validateAmount(
                    v,
                    isArabic: l10n.isArabic,
                  ),
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: recordAsTx,
                  onChanged: (v) => setStateDialog(() => recordAsTx = v ?? true),
                  title: Text(
                    l10n.recordPaymentInBalance,
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(dialogCtx, true);
                }
              },
              child: Text(l10n.save),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) {
      amountCtrl.dispose();
      return;
    }

    final amount = CurrencyFormatter.parseAmount(amountCtrl.text) ?? 0;
    amountCtrl.dispose();
    if (amount <= 0) return;

    await context.read<DebtProvider>().recordPayment(
          debtId: debt.id,
          paymentAmount: amount,
          recordAsTransaction: recordAsTx,
          transactionProvider: context.read<TransactionProvider>(),
          isArabic: l10n.isArabic,
        );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.incomeColor,
        content: Text(l10n.paymentRecordedMsg),
      ),
    );
  }

  Future<void> _confirmDelete(DebtModel debt) async {
    final l10n = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.delete),
        content: Text(
          l10n.isArabic
              ? 'هل تريد حذف سجل الدين الخاص بـ «${debt.personName}»؟'
              : 'Delete debt record for "${debt.personName}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppTheme.expenseColor),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await context.read<DebtProvider>().deleteDebt(debt.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final currency = context.watch<ThemeProvider>().currency;
    final debtProvider = context.watch<DebtProvider>();
    final items = _applyFilter(debtProvider.debts);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.debtsTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openDebtForm(),
        icon: const Icon(Icons.add),
        label: Text(l10n.addDebt),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: _SummaryBox(
                    title: l10n.owedToMe,
                    amount: CurrencyFormatter.format(
                      debtProvider.totalOwedToMe,
                      currency,
                      isArabic: l10n.isArabic,
                    ),
                    color: AppTheme.incomeColor,
                    icon: Icons.call_received_rounded,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SummaryBox(
                    title: l10n.owedByMe,
                    amount: CurrencyFormatter.format(
                      debtProvider.totalOwedByMe,
                      currency,
                      isArabic: l10n.isArabic,
                    ),
                    color: AppTheme.expenseColor,
                    icon: Icons.call_made_rounded,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _filterChip(_DebtFilter.all, l10n.all),
                _filterChip(_DebtFilter.owedToMe, l10n.owedToMe),
                _filterChip(_DebtFilter.owedByMe, l10n.owedByMe),
                _filterChip(_DebtFilter.settled, l10n.settledLabel),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: items.isEmpty
                ? EmptyStateWidget(
                    icon: Icons.handshake_outlined,
                    title: l10n.noDebtsYet,
                    subtitle: l10n.noDebtsSub,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final debt = items[index];
                      return _DebtCard(
                        debt: debt,
                        currency: currency,
                        onPay: () => _openPaymentDialog(debt),
                        onEdit: () => _openDebtForm(existing: debt),
                        onDelete: () => _confirmDelete(debt),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(_DebtFilter value, String label) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        selected: _filter == value,
        label: Text(label),
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
  }
}

class _SummaryBox extends StatelessWidget {
  final String title;
  final String amount;
  final Color color;
  final IconData icon;

  const _SummaryBox({
    required this.title,
    required this.amount,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 18),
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
            const SizedBox(height: 6),
            Text(
              amount,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  final DebtModel debt;
  final AppCurrency currency;
  final VoidCallback onPay;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _DebtCard({
    required this.debt,
    required this.currency,
    required this.onPay,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final isOwedToMe = debt.direction == DebtDirection.owedToMe;
    final accent = debt.isSettled
        ? Colors.grey
        : (isOwedToMe ? AppTheme.incomeColor : AppTheme.expenseColor);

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
                    isOwedToMe
                        ? Icons.call_received_rounded
                        : Icons.call_made_rounded,
                    color: accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              debt.personName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          if (debt.isOverdue) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.expenseColor
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                l10n.overdueBadge,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppTheme.expenseColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        isOwedToMe ? l10n.owedToMe : l10n.owedByMe,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      CurrencyFormatter.format(
                        debt.isSettled
                            ? debt.totalAmount
                            : debt.remainingAmount,
                        currency,
                        isArabic: l10n.isArabic,
                      ),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: accent,
                      ),
                    ),
                    if (!debt.isSettled && debt.paidAmount > 0)
                      Text(
                        '${l10n.paidLabel}: ${CurrencyFormatter.format(debt.paidAmount, currency, isArabic: l10n.isArabic)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ],
            ),
            if (debt.note.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                debt.note,
                style: TextStyle(
                  fontSize: 12.5,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (debt.dueDate != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.event_outlined,
                    size: 14,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    DateFormatter.formatShortDate(
                      debt.dueDate!,
                      isArabic: l10n.isArabic,
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: debt.progressRatio,
                minHeight: 6,
                backgroundColor: accent.withValues(alpha: 0.14),
                color: accent,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (!debt.isSettled)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onPay,
                      icon: const Icon(Icons.payments_outlined, size: 17),
                      label: Text(l10n.recordPayment),
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle,
                          color: AppTheme.incomeColor,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          l10n.settledLabel,
                          style: const TextStyle(
                            color: AppTheme.incomeColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(width: 6),
                IconButton(
                  tooltip: l10n.edit,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: onEdit,
                ),
                IconButton(
                  tooltip: l10n.delete,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: AppTheme.expenseColor,
                  ),
                  onPressed: onDelete,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DebtFormSheet extends StatefulWidget {
  final DebtModel? existing;

  const _DebtFormSheet({this.existing});

  @override
  State<_DebtFormSheet> createState() => _DebtFormSheetState();
}

class _DebtFormSheetState extends State<_DebtFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _personCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late DebtDirection _direction;
  DateTime? _dueDate;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _personCtrl.text = e.personName;
      _amountCtrl.text =
          CurrencyFormatter.formatNumber(e.totalAmount).replaceAll(',', '');
      _noteCtrl.text = e.note;
      _direction = e.direction;
      _dueDate = e.dueDate;
    } else {
      _direction = DebtDirection.owedToMe;
    }
  }

  @override
  void dispose() {
    _personCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amount = CurrencyFormatter.parseAmount(_amountCtrl.text);
    if (amount == null || amount <= 0) return;

    final provider = context.read<DebtProvider>();
    final e = widget.existing;
    if (e != null) {
      await provider.updateDebt(
        e.copyWith(
          personName: _personCtrl.text.trim(),
          totalAmount: amount,
          direction: _direction,
          note: _noteCtrl.text.trim(),
          dueDate: _dueDate,
          clearDueDate: _dueDate == null,
        ),
      );
    } else {
      await provider.addDebt(
        personName: _personCtrl.text.trim(),
        totalAmount: amount,
        direction: _direction,
        note: _noteCtrl.text.trim(),
        dueDate: _dueDate,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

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
                widget.existing == null ? l10n.addDebt : l10n.editDebt,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<DebtDirection>(
                  segments: [
                    ButtonSegment(
                      value: DebtDirection.owedToMe,
                      label: Text(l10n.owedToMe),
                      icon: const Icon(Icons.call_received_rounded, size: 18),
                    ),
                    ButtonSegment(
                      value: DebtDirection.owedByMe,
                      label: Text(l10n.owedByMe),
                      icon: const Icon(Icons.call_made_rounded, size: 18),
                    ),
                  ],
                  selected: {_direction},
                  onSelectionChanged: (s) =>
                      setState(() => _direction = s.first),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _personCtrl,
                decoration: InputDecoration(
                  labelText: l10n.personNameLabel,
                  hintText: l10n.personNameHint,
                  prefixIcon: const Icon(Icons.person_outline),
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
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _dueDate ??
                              DateTime.now().add(const Duration(days: 7)),
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(
                            const Duration(days: 365 * 5),
                          ),
                        );
                        if (picked != null && mounted) {
                          setState(() => _dueDate = picked);
                        }
                      },
                      icon: const Icon(Icons.event_outlined, size: 18),
                      label: Text(
                        _dueDate == null
                            ? l10n.dueDateOptional
                            : DateFormatter.formatShortDate(
                                _dueDate!,
                                isArabic: l10n.isArabic,
                              ),
                      ),
                    ),
                  ),
                  if (_dueDate != null)
                    IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _dueDate = null),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteCtrl,
                decoration: InputDecoration(
                  labelText: l10n.noteOptional,
                  prefixIcon: const Icon(Icons.notes_outlined),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _save,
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
