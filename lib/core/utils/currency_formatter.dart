import 'package:intl/intl.dart';

enum AppCurrency {
  yer('YER', 'ريال يمني', 'ر.ي'),
  sar('SAR', 'ريال سعودي', 'ر.س'),
  aed('AED', 'درهم إماراتي', 'د.إ'),
  egp('EGP', 'جنيه مصري', 'ج.م'),
  usd('USD', 'دولار أمريكي', r'$');

  final String code;
  final String fullName;
  final String symbol;

  const AppCurrency(this.code, this.fullName, this.symbol);

  static AppCurrency fromCode(String? code) {
    return AppCurrency.values.firstWhere(
      (c) => c.code == code,
      orElse: () => AppCurrency.yer,
    );
  }
}

/// تنسيق موحّد للمبالغ وتحويل الأرقام العربية والفارسية إلى أرقام قياسية.
class CurrencyFormatter {
  CurrencyFormatter._();

  static final NumberFormat _numberFormat = NumberFormat('#,##0.##', 'en');

  static const Map<String, String> _arabicDigits = {
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
    '۰': '0',
    '۱': '1',
    '۲': '2',
    '۳': '3',
    '۴': '4',
    '۵': '5',
    '۶': '6',
    '۷': '7',
    '۸': '8',
    '۹': '9',
    '٫': '.',
    '،': '',
  };

  /// يحول الأرقام العربية/الفارسية والفاصلة العشرية العربية إلى صيغة رقمية صالحة.
  static String normalizeNumerals(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(_arabicDigits[ch] ?? ch);
    }
    return buffer.toString().replaceAll(',', '').trim();
  }

  /// يحلل النص إلى مبلغ رقمي مع دعم الأرقام العربية والفواصل.
  static double? parseAmount(String input) {
    final normalized = normalizeNumerals(input);
    if (normalized.isEmpty) return null;
    final value = double.tryParse(normalized);
    if (value == null || value.isNaN || value.isInfinite) return null;
    // تقريب لمنزلتين لتفادي أخطاء العائم
    return double.parse(value.toStringAsFixed(2));
  }

  /// يعرض الرقم بفواصل الآلاف بدون أصفار عشرية زائدة (مثل: 10,000 أو 1,500.5).
  static String formatNumber(double amount) {
    if (amount.isNaN || amount.isInfinite) return '0';
    // تجنّب -0
    final clean = amount.abs() < 0.005 ? 0.0 : amount;
    return _numberFormat.format(clean);
  }

  /// يعرض المبلغ متبوعاً برمز العملة الموحّد (مثال: 10,000 ر.ي).
  static String format(
    double amount,
    AppCurrency currency, {
    bool useFullName = false,
  }) {
    final formatted = formatNumber(amount);
    final label = useFullName ? currency.fullName : currency.symbol;
    return '$formatted $label';
  }

  /// يعرض المبلغ مع إشارة + أو - للعمليات.
  static String formatSigned(
    double amount,
    AppCurrency currency, {
    required bool isIncome,
  }) {
    final sign = isIncome ? '+' : '-';
    return '$sign${formatNumber(amount.abs())} ${currency.symbol}';
  }
}
