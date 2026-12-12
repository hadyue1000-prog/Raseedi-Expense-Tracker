import 'package:intl/intl.dart';

enum AppCurrency {
  yer('YER', 'ريال يمني', 'Yemeni Rial', 'ر.ي', 'YER'),
  sar('SAR', 'ريال سعودي', 'Saudi Riyal', 'ر.س', 'SAR'),
  aed('AED', 'درهم إماراتي', 'UAE Dirham', 'د.إ', 'AED'),
  egp('EGP', 'جنيه مصري', 'Egyptian Pound', 'ج.م', 'EGP'),
  usd('USD', 'دولار أمريكي', 'US Dollar', r'$', r'$');

  final String code;
  final String fullNameAr;
  final String fullNameEn;
  final String symbolAr;
  final String symbolEn;

  const AppCurrency(
    this.code,
    this.fullNameAr,
    this.fullNameEn,
    this.symbolAr,
    this.symbolEn,
  );

  String get fullName => fullNameAr;
  String get symbol => symbolAr;

  String localizedFullName(bool isArabic) => isArabic ? fullNameAr : fullNameEn;
  String localizedSymbol(bool isArabic) => isArabic ? symbolAr : symbolEn;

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

  static String normalizeNumerals(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      buffer.write(_arabicDigits[ch] ?? ch);
    }
    return buffer.toString().replaceAll(',', '').trim();
  }

  static double? parseAmount(String input) {
    final normalized = normalizeNumerals(input);
    if (normalized.isEmpty) return null;
    final value = double.tryParse(normalized);
    if (value == null || value.isNaN || value.isInfinite) return null;
    return double.parse(value.toStringAsFixed(2));
  }

  static String formatNumber(double amount) {
    if (amount.isNaN || amount.isInfinite) return '0';
    final clean = amount.abs() < 0.005 ? 0.0 : amount;
    return _numberFormat.format(clean);
  }

  static String format(
    double amount,
    AppCurrency currency, {
    bool useFullName = false,
    bool isArabic = true,
  }) {
    final formatted = formatNumber(amount);
    final label = useFullName
        ? currency.localizedFullName(isArabic)
        : currency.localizedSymbol(isArabic);
    return '$formatted $label';
  }

  static String formatSigned(
    double amount,
    AppCurrency currency, {
    required bool isIncome,
    bool isArabic = true,
  }) {
    final sign = isIncome ? '+' : '-';
    return '$sign${formatNumber(amount.abs())} ${currency.localizedSymbol(isArabic)}';
  }
}
