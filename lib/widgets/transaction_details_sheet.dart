import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import '../models/transaction_model.dart';
import '../providers/category_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import '../screens/add_edit_transaction_screen.dart';

/// نافذة تفاصيل العملية الموحّدة (ثنائية اللغة مع التعديل والحذف والتراجع).
class TransactionDetailsSheet {
  TransactionDetailsSheet._();

  static Future<void> show(
    BuildContext parentContext,
    TransactionModel transaction,
  ) async {
    final l10n = parentContext.l10n;
    final currency = parentContext.read<ThemeProvider>().currency;
    final category = parentContext
        .read<CategoryProvider>()
        .findByName(transaction.category, transaction.type);

    final isIncome = transaction.type == TransactionType.income;
    final color = isIncome ? AppTheme.incomeColor : AppTheme.expenseColor;
    final badgeColor = category?.color ?? color;
    final badgeIcon = category?.icon ??
        (isIncome ? Icons.arrow_downward : Icons.arrow_upward);
    final localizedCat = l10n.localizeCategoryName(transaction.category);

    await showModalBottomSheet<void>(
      context: parentContext,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color:
                            Theme.of(sheetContext).colorScheme.outlineVariant,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: badgeColor.withValues(alpha: 0.14),
                        child: Icon(badgeIcon, color: badgeColor, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              transaction.title == transaction.category
                                  ? localizedCat
                                  : transaction.title,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                isIncome ? l10n.income : l10n.expense,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        CurrencyFormatter.formatSigned(
                          transaction.amount,
                          currency,
                          isIncome: isIncome,
                          isArabic: l10n.isArabic,
                        ),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: color,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 14),
                  _DetailRow(
                    icon: Icons.category_outlined,
                    label: l10n.category,
                    value: localizedCat,
                  ),
                  const SizedBox(height: 12),
                  _DetailRow(
                    icon: Icons.calendar_today_outlined,
                    label: l10n.dateAndTime,
                    value: DateFormatter.formatDateTime(
                      transaction.date,
                      isArabic: l10n.isArabic,
                    ),
                  ),
                  if (transaction.note.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _DetailRow(
                      icon: Icons.notes_outlined,
                      label: l10n.note,
                      value: transaction.note,
                    ),
                  ],
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            Navigator.push(
                              parentContext,
                              MaterialPageRoute(
                                builder: (_) => AddEditTransactionScreen(
                                  existingTransaction: transaction,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.edit_outlined),
                          label: Text(l10n.edit),
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            confirmAndDelete(parentContext, transaction);
                          },
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppTheme.expenseColor,
                          ),
                          label: Text(
                            l10n.delete,
                            style: const TextStyle(color: AppTheme.expenseColor),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: AppTheme.expenseColor,
                              width: 1.2,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  static Future<void> confirmAndDelete(
    BuildContext parentContext,
    TransactionModel transaction,
  ) async {
    final l10n = parentContext.l10n;
    final confirmed = await showDialog<bool>(
      context: parentContext,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.deleteTransaction),
        content: Text(l10n.confirmDeleteTx(transaction.title)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.expenseColor),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !parentContext.mounted) return;
    await deleteWithUndo(parentContext, transaction);
  }

  static Future<void> deleteWithUndo(
    BuildContext context,
    TransactionModel transaction,
  ) async {
    final l10n = context.l10n;
    final provider = context.read<TransactionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final removed = await provider.deleteTransaction(transaction.id);
    if (removed == null) return;

    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.deletedTx(removed.title)),
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: () {
            provider.restoreTransaction(removed);
          },
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
