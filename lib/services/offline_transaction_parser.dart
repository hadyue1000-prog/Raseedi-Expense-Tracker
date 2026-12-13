import 'package:uuid/uuid.dart';
import '../models/chat_message.dart';
import '../models/transaction_model.dart';
import 'local_ai/financial_text_normalizer.dart';
import 'local_ai/on_device_classifier.dart';

/// محلّل العمليات المالية المحلي الذكي مع حارس صارم يمنع تفسير الأرقام غير المالية كعمليات.
class OfflineTransactionParser {
  OfflineTransactionParser._();

  static const _uuid = Uuid();
  static final OnDeviceCategoryModel _defaultModel = OnDeviceCategoryModel();

  /// أفعال ومؤشرات مالية صريحة تؤكد أن الرقم في الجملة يمثل مبلغاً مالياً فعلياً.
  static final RegExp _explicitMoneyCueRegex = RegExp(
    r'('
    r'صرفت|دفعت|اشتريت|شريت|حاسبت|كلفني|تكلفه|اتغديت|تغديت|افطرت|فطرت|اتعشيت|تعشيت|'
    r'ركبت|شحنت|عبيت|حولت|حول لي|اعطاني|ارسل لي|استلمت|قبضت|سجل|اضف|مصروف|دخل|راتب|ايجار|فاتوره|'
    r'ريال|ر\.ي|ر\.س|دولار|درهم|جنيه|\$|'
    r'(?:^|\s)بـ?\s*\d|'
    r'\b(?:spent|paid|bought|cost|received|earned|salary|allowance|income|rent|bill|log|add|yer|sar|usd)\b'
    r')',
    caseSensitive: false,
  );

  /// أنماط رقمية غير مالية (الوقت، العمر، المعادلات، التواريخ، المدد الزمنية، أرقام الهواتف).
  static final RegExp _nonMonetaryNoiseRegex = RegExp(
    // معادلات رياضية مثل 5 + 5 أو 10 * 2
    r'\b\d+(?:\.\d+)?\s*[\+\-\*\/×÷=]\s*\d+(?:\.\d+)?\b|'
    // الساعة والوقت مثل 10:30 أو الساعة 9
    r'\b\d{1,2}:\d{2}\b|'
    r'(?:الساعه|الساعة|ساعه|ساعة)\s*\d+|'
    // العمر والسنوات مثل عمري 22 سنة أو عام 2026
    r'(?:عمري|عمره|عمرها)\s*\d+(?:\s*(?:سنه|سنة|عام))?|'
    r'\b\d+\s*(?:سنه|سنة|سنوات|اعوام|أعوام|ساعه|ساعة|ساعات|دقيقه|دقيقة|دقائق|ثانيه|ثانية|ثواني|شهور|اشهر|أشهر|years?\s*old|hours?|mins?|minutes?|seconds?)\b|'
    // تواريخ تقويمية مثل 15/12/2026 أو 2026-12-13
    r'\b\d{1,4}[\/\-]\d{1,2}[\/\-]\d{1,4}\b|'
    // نسب مئوية مثل 20%
    r'\b\d+(?:\.\d+)?\s*%|'
    // أرقام هواتف أو معرفات طويلة جداً (9 أرقام فأكثر بدون عملة)
    r'\b\d{9,}\b',
    caseSensitive: false,
  );

  /// يحلّل جملة طبيعية (عربية أو إنجليزية) ويستخرج عملية أو أكثر مع التاريخ والتصنيف الذكي.
  static List<ParsedTransaction> parse(
    String rawText, {
    List<String> availableExpenseCategories = const [],
    List<String> availableIncomeCategories = const [],
    OnDeviceCategoryModel? categoryModel,
    DateTime? now,
  }) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return const [];

    final normWhole = FinancialTextNormalizer.normalize(trimmed);

    // منع استخراج أي عمليات من جمل صريحة خارج النطاق (مثل «مباراة ريال مدريد الساعة 9»)
    if (_looksNonFinancialContext(normWhole)) return const [];

    final model = categoryModel ?? _defaultModel;
    final referenceNow = now ?? DateTime.now();

    // 1. اكتشاف التاريخ النسبي على مستوى الجملة بأكملها
    final globalDate = FinancialTextNormalizer.extractRelativeDate(
      trimmed,
      now: referenceNow,
    );
    final hasExplicitRelativeDate = !_isSameCalendarDay(globalDate, referenceNow);

    // 2. إزالة عبارات التاريخ الرقمية والأرقام غير المالية (الوقت، العمر، المعادلات...)
    final dateCleaned = FinancialTextNormalizer.stripRelativeDatePhrases(trimmed);
    final noiseCleaned = dateCleaned
        .replaceAll(_nonMonetaryNoiseRegex, ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (noiseCleaned.isEmpty) return const [];

    final withDigits = FinancialTextNormalizer.replaceSpokenNumbers(noiseCleaned);

    final numberMatches = RegExp(r'\d+(?:\.\d+)?').allMatches(withDigits).toList();
    if (numberMatches.isEmpty) return const [];

    final segments = numberMatches.length > 1
        ? _splitIntoSegments(withDigits)
        : [withDigits];

    final wholeHasMoneyCue = _explicitMoneyCueRegex.hasMatch(
      FinancialTextNormalizer.normalize(withDigits),
    );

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

      // بوابة منع الهلوسة: يجب توفر مؤشر مالي صريح أو مطابقة كلمة فئة/بند حقيقية!
      final normSeg = FinancialTextNormalizer.normalize(cleaned);
      final hasSegMoneyCue = _explicitMoneyCueRegex.hasMatch(normSeg);
      final hasStrongCategoryMatch =
          prediction.matchedWordCount > 0 && prediction.confidence >= 0.45;

      if (!hasSegMoneyCue && !wholeHasMoneyCue && !hasStrongCategoryMatch) {
        continue;
      }

      // منع تحويل سنة تقويمية مفردة مثل «2026» دون مؤشر مالي صريح
      if (!hasSegMoneyCue &&
          !wholeHasMoneyCue &&
          amount >= 1900 &&
          amount <= 2100 &&
          !hasStrongCategoryMatch) {
        continue;
      }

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

  static bool _looksNonFinancialContext(String norm) {
    return RegExp(
      r'(?:^|\s)('
      r'ريال مدريد|برشلونه|مباراه|كم يساوي|معادله|الساعه|كم الساعه|عمري|'
      r'الحرب العالميه|درجه الحراره|الطقس|بايثون|كود|ترجم|وصفه|'
      r'real madrid|barcelona|what time|how old|years old|world war|temperature|weather|python|solve'
      r')(?=$|\s)',
      caseSensitive: false,
    ).hasMatch(norm);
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
