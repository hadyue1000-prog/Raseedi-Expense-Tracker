import 'package:uuid/uuid.dart';
import '../core/utils/currency_formatter.dart';
import '../models/chat_message.dart';
import '../models/transaction_model.dart';

class OfflineTransactionParser {
  OfflineTransactionParser._();

  static const _uuid = Uuid();

  static const List<String> _incomeKeywords = [
    'راتب',
    'أعطاني',
    'اعطاني',
    'أرسل',
    'ارسل',
    'حول لي',
    'حوّل لي',
    'استلمت',
    'قبضت',
    'مكافأة',
    'مكافاه',
    'منحة',
    'منحه',
    'دخل',
    'جائزة',
    'جائزه',
    'مصروف من',
    'أبوي',
    'ابوي',
    'أمي',
    'امي',
    'الوالد',
    'هدية',
    'هديه',
    'salary',
    'income',
    'received',
    'allowance',
    'bonus',
    'scholarship',
    'gift',
    'earned',
  ];

  static const Map<String, List<String>> _categoryKeywords = {
    'أكل': [
      'أكل',
      'اكل',
      'غداء',
      'غدا',
      'اتغديت',
      'تغديت',
      'فطور',
      'افطرت',
      'فطرت',
      'عشاء',
      'عشا',
      'اتعشيت',
      'تعشيت',
      'قهوة',
      'قهوه',
      'شاي',
      'عصير',
      'مطعم',
      'بوفية',
      'بوفيه',
      'كافتيريا',
      'ماء',
      'سندويش',
      'شاورما',
      'برجر',
      'بيتزا',
      'food',
      'lunch',
      'dinner',
      'breakfast',
      'coffee',
      'tea',
      'meal',
      'restaurant',
      'burger',
      'pizza',
    ],
    'مواصلات': [
      'مواصلات',
      'باص',
      'تاكسي',
      'متر',
      'أوبر',
      'اوبر',
      'كريم',
      'بنزين',
      'بترول',
      'وقود',
      'مشوار',
      'أجرة',
      'اجرة',
      'ركبت',
      'bus',
      'taxi',
      'uber',
      'fuel',
      'gas',
      'transport',
      'ride',
    ],
    'دراسة': [
      'دراسة',
      'دراسه',
      'كتب',
      'كتاب',
      'ملزمة',
      'ملزمه',
      'طباعة',
      'طباعه',
      'تصوير',
      'قرطاسية',
      'قلم',
      'دفتر',
      'رسوم',
      'جامعة',
      'جامعه',
      'كلية',
      'كليه',
      'محاضرة',
      'book',
      'books',
      'study',
      'tuition',
      'university',
      'print',
      'course',
    ],
    'إنترنت': [
      'إنترنت',
      'انترنت',
      'نت',
      'باقة',
      'باقه',
      'شحن',
      'شحنت',
      'رصيد',
      'كروت',
      'كرت',
      'واي فاي',
      'اشتراك',
      'internet',
      'wifi',
      'data',
      'subscription',
      'mobile',
    ],
    'سكن': [
      'سكن',
      'إيجار',
      'ايجار',
      'كهرباء',
      'مياه',
      'غاز',
      'فاتورة',
      'فاتوره',
      'صيانة',
      'rent',
      'housing',
      'electricity',
      'water',
      'bill',
    ],
  };

  static const Map<String, List<String>> _incomeCategoryKeywords = {
    'مصروف والدين': [
      'أبوي',
      'ابوي',
      'أمي',
      'امي',
      'الوالد',
      'أهلي',
      'اهلي',
      'مصروف',
      'allowance',
      'parents',
    ],
    'عمل جزئي': [
      'راتب',
      'شغل',
      'عمل',
      'مشروع',
      'توصيل',
      'دوام',
      'salary',
      'job',
      'freelance',
      'work',
    ],
    'منحة دراسية': ['منحة', 'منحه', 'مكافأة', 'مكافاه', 'scholarship', 'grant'],
    'جائزة': ['جائزة', 'جائزه', 'هدية', 'هديه', 'مسابقة', 'prize', 'gift', 'bonus'],
  };

  /// يحاول استخراج عملية أو أكثر من نص عربي (مثل: "اتغديت ب 1500 وباص ب 300").
  static List<ParsedTransaction> parse(
    String rawText, {
    List<String> availableExpenseCategories = const [],
    List<String> availableIncomeCategories = const [],
  }) {
    final normalized = CurrencyFormatter.normalizeNumerals(rawText);
    if (normalized.isEmpty) return [];

    // تقسيم الجملة عند أدوات العطف إن وجدت عدة أرقام
    final numberMatches = RegExp(r'\d+(?:\.\d+)?').allMatches(normalized).toList();
    if (numberMatches.isEmpty) return [];

    final segments = numberMatches.length > 1
        ? _splitIntoSegments(normalized)
        : [normalized];

    final results = <ParsedTransaction>[];
    for (final segment in segments) {
      final cleaned = segment.trim();
      if (cleaned.isEmpty) continue;
      final match = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(cleaned);
      if (match == null) continue;

      final amount = double.tryParse(match.group(1)!);
      if (amount == null || amount <= 0) continue;

      final lower = cleaned.toLowerCase();
      final isIncome = _incomeKeywords.any((kw) => lower.contains(kw));
      final type = isIncome ? TransactionType.income : TransactionType.expense;

      final category = _detectCategory(
        lower,
        type: type,
        availableCategories: isIncome
            ? availableIncomeCategories
            : availableExpenseCategories,
      );

      final title = _buildTitle(cleaned, category);

      results.add(
        ParsedTransaction(
          id: _uuid.v4(),
          type: type,
          amount: double.parse(amount.toStringAsFixed(2)),
          category: category,
          title: title,
          note: cleaned,
        ),
      );
    }

    return results;
  }

  static List<String> _splitIntoSegments(String text) {
    final sepRegex = RegExp(
      r'[,،\n]+|\s+ثم\s+|\s+و\s+|\s+و(?=\S)|\s+and\s+',
      caseSensitive: false,
    );
    final hasDigit = RegExp(r'\d');
    final segments = <String>[];

    int start = 0;
    for (final match in sepRegex.allMatches(text)) {
      final before = text.substring(start, match.start);
      final after = text.substring(match.end);
      // لا نفصل إلا إذا كان قبل الفاصل وبعده أرقام لتجنب كسر كلمات مثل «مصروف والدين»
      if (hasDigit.hasMatch(before) && hasDigit.hasMatch(after)) {
        segments.add(before.trim());
        start = match.end;
      }
    }
    final tail = text.substring(start).trim();
    if (tail.isNotEmpty) segments.add(tail);
    return segments;
  }

  static String _detectCategory(
    String text, {
    required TransactionType type,
    required List<String> availableCategories,
  }) {
    // 1. مطابقة مباشرة مع أي تصنيف مخصص لدى المستخدم
    for (final cat in availableCategories) {
      if (cat != 'أخرى' && text.contains(cat)) {
        return cat;
      }
    }

    // 2. مطابقة مع قاموس الكلمات المفتاحية
    final map =
        type == TransactionType.income ? _incomeCategoryKeywords : _categoryKeywords;
    for (final entry in map.entries) {
      if (entry.value.any((kw) => text.contains(kw))) {
        if (availableCategories.isEmpty ||
            availableCategories.contains(entry.key)) {
          return entry.key;
        }
      }
    }

    return 'أخرى';
  }

  static String _buildTitle(String segment, String fallbackCategory) {
    final withoutNumbers = segment
        .replaceAll(RegExp(r'\bبـ?\s*\d+(?:\.\d+)?'), '')
        .replaceAll(RegExp(r'\d+(?:\.\d+)?'), '')
        .replaceAll(RegExp(r'ريال(?:\s*يمني|\s*سعودي)?|ر\.ي|ر\.س|\$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (withoutNumbers.isEmpty || withoutNumbers.length > 35) {
      return fallbackCategory;
    }
    return withoutNumbers;
  }
}
