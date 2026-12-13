import 'package:uuid/uuid.dart';
import '../models/chat_message.dart';
import '../models/transaction_model.dart';
import 'local_ai/financial_text_normalizer.dart';
import 'local_ai/on_device_classifier.dart';

/// محلّل العمليات المالية المحلي الذكي (يدعم الأرقام الكلامية، اللهجات، التواريخ النسبية، والتصنيف بالتعلّم الآلي).
class OfflineTransactionParser {
  OfflineTransactionParser._();

  static const _uuid = Uuid();
  static final OnDeviceCategoryModel _defaultModel = OnDeviceCategoryModel();

  /// يحلّل جملة طبيعية (عربية أو إنجليزية) ويستخرج عملية أو أكثر مع التاريخ والتصنيف الذكي.
  ///
  /// أمثلة مدعومة:
  /// - «اتغديت ب ١٥٠٠ وركبت باص ب 300»
  /// - «اتغديت بألف وخمسمية وباص بميتين أمس»
  /// - «أبوي أعطاني عشرين ألف»
  /// - «Spent five hundred on lunch and 300 on bus yesterday»
  static List<ParsedTransaction> parse(
    String rawText, {
    List<String> availableExpenseCategories = const [],
    List<String> availableIncomeCategories = const [],
    OnDeviceCategoryModel? categoryModel,
    DateTime? now,
  }) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return const [];

    final model = categoryModel ?? _defaultModel;
    final referenceNow = now ?? DateTime.now();

    // 1. اكتشاف التاريخ النسبي على مستوى الجملة بأكملها
    final globalDate = FinancialTextNormalizer.extractRelativeDate(
      trimmed,
      now: referenceNow,
    );
    final hasExplicitRelativeDate = !_isSameCalendarDay(globalDate, referenceNow);

    // 2. إزالة عبارات التاريخ الرقمية مثل «قبل 3 أيام» ثم تحويل الأرقام الكلامية
    final dateCleaned = FinancialTextNormalizer.stripRelativeDatePhrases(trimmed);
    final withDigits = FinancialTextNormalizer.replaceSpokenNumbers(dateCleaned);

    final numberMatches = RegExp(r'\d+(?:\.\d+)?').allMatches(withDigits).toList();
    if (numberMatches.isEmpty) return const [];

    final segments = numberMatches.length > 1
        ? _splitIntoSegments(withDigits)
        : [withDigits];

    final results = <ParsedTransaction>[];
    for (final segment in segments) {
      final cleaned = segment.trim();
      if (cleaned.isEmpty) continue;

      final match = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(cleaned);
      if (match == null) continue;

      final amount = double.tryParse(match.group(1)!);
      if (amount == null || amount <= 0) continue;

      final type = model.predictType(cleaned);
      final prediction = model.predictCategory(
        cleaned,
        type: type,
        availableCategories: type == TransactionType.income
            ? availableIncomeCategories
            : availableExpenseCategories,
      );

      final title = _buildTitle(cleaned, prediction.label);

      results.add(
        ParsedTransaction(
          id: _uuid.v4(),
          type: type,
          amount: double.parse(amount.toStringAsFixed(2)),
          category: prediction.label,
          title: title,
          note: trimmed,
          date: hasExplicitRelativeDate ? globalDate : null,
        ),
      );
    }

    return results;
  }

  static bool _isSameCalendarDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static List<String> _splitIntoSegments(String text) {
    final sepRegex = RegExp(
      r'[,،\n]+|\s+ثم\s+|\s+و\s+|\s+و(?=\S)|\s+and\s+|\s+plus\s+',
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

  static String _buildTitle(String segment, String fallbackCategory) {
    final withoutNumbers = segment
        .replaceAll(RegExp(r'(?:^|\s)بـ?\s*\d+(?:\.\d+)?'), ' ')
        .replaceAll(RegExp(r'\d+(?:\.\d+)?'), '')
        .replaceAll(
          RegExp(
            r'ريال(?:\s*يمني|\s*سعودي)?|ر\.ي|ر\.س|دولار|\$|\b(?:yer|sar|usd|spent|paid|for|on)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (withoutNumbers.isEmpty || withoutNumbers.length > 35) {
      return fallbackCategory;
    }
    return withoutNumbers;
  }
}
