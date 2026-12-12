import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import '../models/transaction_model.dart';
import '../providers/category_provider.dart';
import '../providers/theme_provider.dart';

/// بطاقة موحّدة لعرض عملية مالية واحدة بأيقونة ولون تصنيفها الحقيقي.
class TransactionTile extends StatelessWidget {
  final TransactionModel transaction;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool showDate;

  const TransactionTile({
    super.key,
    required this.transaction,
    this.onTap,
    this.onLongPress,
    this.showDate = true,
  });

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;
    final amountColor =
        isIncome ? AppTheme.incomeColor : AppTheme.expenseColor;
    final currency = context.watch<ThemeProvider>().currency;
    final category = context
        .watch<CategoryProvider>()
        .findByName(transaction.category, transaction.type);

    final badgeColor = category?.color ?? amountColor;
    final badgeIcon = category?.icon ??
        (isIncome ? Icons.arrow_downward : Icons.arrow_upward);

    final showCategorySeparately =
        transaction.title.trim() != transaction.category.trim();

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onTap: onTap,
        onLongPress: onLongPress,
        leading: CircleAvatar(
          backgroundColor: badgeColor.withValues(alpha: 0.14),
          child: Icon(badgeIcon, color: badgeColor, size: 21),
        ),
        title: Text(
          transaction.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showCategorySeparately)
              Text(
                transaction.category,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            if (transaction.note.isNotEmpty &&
                transaction.note.trim() != transaction.title.trim())
              Text(
                transaction.note,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            if (showDate)
              Text(
                DateFormatter.formatShortDate(transaction.date),
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
          ],
        ),
        trailing: Text(
          CurrencyFormatter.formatSigned(
            transaction.amount,
            currency,
            isIncome: isIncome,
          ),
          textDirection: TextDirection.ltr,
          style: TextStyle(
            color: amountColor,
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
        ),
      ),
    );
  }
}
