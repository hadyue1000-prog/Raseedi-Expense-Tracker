import 'dart:ui' show Locale;
import '../l10n/app_localizations.dart';
import '../../models/transaction_model.dart';
import 'currency_formatter.dart';

/// مُولّد تقارير CSV متوافق مع Microsoft Excel وGoogle Sheets (مع UTF-8 BOM للغة العربية).
class CsvExporter {
  CsvExporter._();

  static String generateTransactionsCsv(
    List<TransactionModel> transactions, {
    required AppCurrency currency,
    required bool isArabic,
  }) {
    final l10n = AppLocalizations(Locale(isArabic ? 'ar' : 'en'));
    final buf = StringBuffer();

    // UTF-8 BOM لضمان فتح النصوص العربية بسلاسة في Microsoft Excel دون تشوّه
    buf.write('\uFEFF');

    final headers = isArabic
        ? ['التاريخ', 'الوقت', 'النوع', 'العنوان', 'التصنيف', 'المبلغ', 'العملة', 'ملاحظة']
        : ['Date', 'Time', 'Type', 'Title', 'Category', 'Amount', 'Currency', 'Note'];
    buf.writeln(headers.map(_escapeCell).join(','));

    final sorted = [...transactions]..sort((a, b) => b.date.compareTo(a.date));
    double totalIncome = 0;
    double totalExpense = 0;

    for (final tx in sorted) {
      if (tx.type == TransactionType.income) {
        totalIncome += tx.amount;
      } else {
        totalExpense += tx.amount;
      }

      final dateStr =
          '${tx.date.year.toString().padLeft(4, '0')}-${tx.date.month.toString().padLeft(2, '0')}-${tx.date.day.toString().padLeft(2, '0')}';
      final timeStr =
          '${tx.date.hour.toString().padLeft(2, '0')}:${tx.date.minute.toString().padLeft(2, '0')}';
      final typeLabel = tx.type == TransactionType.income
          ? l10n.income
          : l10n.expense;
      final catLabel = l10n.localizeCategoryName(tx.category);
      final signedAmount = tx.type == TransactionType.income
          ? tx.amount.toStringAsFixed(2)
          : (-tx.amount).toStringAsFixed(2);

      buf.writeln(
        [
          dateStr,
          timeStr,
          typeLabel,
          tx.title,
          catLabel,
          signedAmount,
          currency.code,
          tx.note,
        ].map(_escapeCell).join(','),
      );
    }

    // سطر ملخص في نهاية الجدول
    buf.writeln();
    buf.writeln(
      [
        isArabic ? 'إجمالي الدخل' : 'Total Income',
        totalIncome.toStringAsFixed(2),
        currency.code,
      ].map(_escapeCell).join(','),
    );
    buf.writeln(
      [
        isArabic ? 'إجمالي المصروفات' : 'Total Expenses',
        totalExpense.toStringAsFixed(2),
        currency.code,
      ].map(_escapeCell).join(','),
    );
    buf.writeln(
      [
        isArabic ? 'الصافي' : 'Net Balance',
        (totalIncome - totalExpense).toStringAsFixed(2),
        currency.code,
      ].map(_escapeCell).join(','),
    );

    return buf.toString();
  }

  static String _escapeCell(String value) {
    final cleaned = value.replaceAll('\r\n', ' ').replaceAll('\n', ' ');
    if (cleaned.contains(',') ||
        cleaned.contains('"') ||
        cleaned.contains('\n')) {
      return '"${cleaned.replaceAll('"', '""')}"';
    }
    return cleaned;
  }
}
