import '../../core/utils/currency_formatter.dart';

/// معالج ومُطبّع نصوص مالي خفيف على الجهاز (عربي فصيح وعامي يمني/خليجي + إنجليزي).
///
/// يوفّر:
/// 1. تطبيع الحروف العربية وإزالة التشكيل وتحويل الأرقام العربية والهندية.
/// 2. استخراج الميزات النصية (كلمات + جذور خفيفة + char 3-grams) لمصنّف التعلّم الآلي.
/// 3. تحويل الأرقام الكلامية العربية والإنجليزية (مثل: «ألف وخمسمية»، «نص ألف»، «1.5k») إلى أرقام دقيقة.
/// 4. استخراج التاريخ النسبي من الجملة (مثل: «أمس»، «أول أمس»، «قبل 3 أيام»، «yesterday»).
class FinancialTextNormalizer {
  FinancialTextNormalizer._();

  static final RegExp _tashkeelRegex =
      RegExp(r'[\u064B-\u065F\u0670\u0640]');
  static final RegExp _nonWordRegex =
      RegExp(r'[^\u0621-\u064Aa-zA-Z0-9\s\.]');
  static final RegExp _multiSpaceRegex = RegExp(r'\s+');

  /// تطبيع موحّد للنص العربي والإنجليزي لتحسين دقة المطابقة والتصنيف.
  static String normalize(String input) {
    var text = CurrencyFormatter.normalizeNumerals(input).toLowerCase();
    text = text.replaceAll(_tashkeelRegex, '');
    text = text
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');
    text = text.replaceAll(_nonWordRegex, ' ');
    return text.replaceAll(_multiSpaceRegex, ' ').trim();
  }

  /// استخراج الميزات النصية لمصنّف Naive Bayes:
  /// - كلمات كاملة مطبّعة
  /// - كلمات بعد تجريد السوابق العربية الشائعة (ال، ب، ل، و، ف)
  /// - ثلاثيات حروف (character 3-grams) للتعامل مع الأخطاء الإملائية وتصريف اللهجات
  static List<String> extractFeatures(String input) {
    final norm = normalize(input);
    if (norm.isEmpty) return const [];

    final features = <String>[];
    final tokens = norm
        .split(' ')
        .where((t) => t.length >= 2 && !_isPureNumber(t) && !_stopWords.contains(t));

    for (final token in tokens) {
      features.add('w:$token');
      final stemmed = _lightStemArabic(token);
      if (stemmed != token && stemmed.length >= 2) {
        features.add('s:$stemmed');
      }
      // ثلاثيات حروف من الكلمة المجرّدة لدعم التصريفات (اتغديت / تغدينا / غداء)
      final base = stemmed.length >= 3 ? stemmed : token;
      if (base.length >= 3) {
        for (int i = 0; i <= base.length - 3; i++) {
          features.add('g:${base.substring(i, i + 3)}');
        }
      }
    }
    return features;
  }

  static bool _isPureNumber(String s) => RegExp(r'^\d+(?:\.\d+)?$').hasMatch(s);

  static String _lightStemArabic(String token) {
    var t = token;
    if (t.length > 4 && t.startsWith('وال')) {
      t = t.substring(3);
    } else if (t.length > 4 && t.startsWith('بال')) {
      t = t.substring(3);
    } else if (t.length > 4 && t.startsWith('لل')) {
      t = t.substring(2);
    } else if (t.length > 3 && t.startsWith('ال')) {
      t = t.substring(2);
    } else if (t.length > 4 &&
        (t.startsWith('و') || t.startsWith('ب') || t.startsWith('ف'))) {
      t = t.substring(1);
    }
    // تجريد لواحق شائعة (ي، نا، ت) في الأفعال اليومية الطويلة
    if (t.length > 4 && (t.endsWith('نا') || t.endsWith('هم'))) {
      t = t.substring(0, t.length - 2);
    }
    return t;
  }

  static const Set<String> _stopWords = {
    'في',
    'من',
    'علي',
    'الي',
    'عن',
    'مع',
    'هذا',
    'هذه',
    'ان',
    'انه',
    'كان',
    'ريال',
    'يمني',
    'سعودي',
    'دولار',
    'the',
    'for',
    'and',
    'on',
    'in',
    'to',
    'of',
    'my',
    'me',
    'is',
    'at',
    'with',
  };

  // ==================== تحويل الأرقام الكلامية ====================

  static const Map<String, double> _arabicUnits = {
    'واحد': 1,
    'واحده': 1,
    'اثنين': 2,
    'اثنان': 2,
    'اتنين': 2,
    'ثلاث': 3,
    'ثلاثه': 3,
    'تلات': 3,
    'تلاته': 3,
    'اربع': 4,
    'اربعه': 4,
    'خمس': 5,
    'خمسه': 5,
    'ست': 6,
    'سته': 6,
    'سبع': 7,
    'سبعه': 7,
    'ثمان': 8,
    'ثماني': 8,
    'ثمانيه': 8,
    'تمانيه': 8,
    'تسع': 9,
    'تسعه': 9,
    'عشر': 10,
    'عشره': 10,
    'احدعش': 11,
    'احدعشر': 11,
    'اثنعش': 12,
    'اثنعشر': 12,
    'خمستعش': 15,
    'خمسه عشر': 15,
    'عشرين': 20,
    'عشرون': 20,
    'ثلاثين': 30,
    'ثلاثون': 30,
    'اربعين': 40,
    'اربعون': 40,
    'خمسين': 50,
    'خمسون': 50,
    'ستين': 60,
    'ستون': 60,
    'سبعين': 70,
    'سبعون': 70,
    'ثمانين': 80,
    'ثمانون': 80,
    'تسعين': 90,
    'تسعون': 90,
  };

  static const Map<String, double> _arabicHundreds = {
    'ميه': 100,
    'مايه': 100,
    'مئه': 100,
    'مائه': 100,
    'ميتين': 200,
    'مايتين': 200,
    'مئتين': 200,
    'مائتين': 200,
    'ميتان': 200,
    'ثلاثميه': 300,
    'ثلاثمايه': 300,
    'ثلاثمئه': 300,
    'ثلاثمائه': 300,
    'تلاتميه': 300,
    'اربعميه': 400,
    'اربعمايه': 400,
    'اربعمئه': 400,
    'اربعمائه': 400,
    'خمسميه': 500,
    'خمسمايه': 500,
    'خمسمئه': 500,
    'خمسمائه': 500,
    'ستميه': 600,
    'ستمايه': 600,
    'ستمئه': 600,
    'ستمائه': 600,
    'سبعميه': 700,
    'سبعمايه': 700,
    'سبعمئه': 700,
    'سبعمائه': 700,
    'ثمانميه': 800,
    'ثمانمايه': 800,
    'ثمانمئه': 800,
    'ثمانمائه': 800,
    'تمانميه': 800,
    'تسعميه': 900,
    'تسعمايه': 900,
    'تسعمئه': 900,
    'تسعمائه': 900,
    'تسميه': 900,
  };

  static const Map<String, double> _arabicThousands = {
    'الف': 1000,
    'الفين': 2000,
    'الفان': 2000,
  };

  static const Map<String, double> _englishNumbers = {
    'one': 1,
    'a': 1,
    'two': 2,
    'three': 3,
    'four': 4,
    'five': 5,
    'six': 6,
    'seven': 7,
    'eight': 8,
    'nine': 9,
    'ten': 10,
    'eleven': 11,
    'twelve': 12,
    'thirteen': 13,
    'fourteen': 14,
    'fifteen': 15,
    'sixteen': 16,
    'seventeen': 17,
    'eighteen': 18,
    'nineteen': 19,
    'twenty': 20,
    'thirty': 30,
    'forty': 40,
    'fifty': 50,
    'sixty': 60,
    'seventy': 70,
    'eighty': 80,
    'ninety': 90,
  };

  /// يحوّل الصيغ المختصرة والأرقام الكلامية داخل النص إلى أرقام صريحة
  /// مثال:
  /// - «اتغديت بألف وخمسمية وباص بميتين» -> «اتغديت ب 1500 وباص ب 200»
  /// - «دفعت 1.5k على السكن» -> «دفعت 1500 على السكن»
  /// - «Spent five hundred on food» -> «Spent 500 on food»
  static String replaceSpokenNumbers(String rawText) {
    var text = CurrencyFormatter.normalizeNumerals(rawText);

    // 1. معالجة فواصل الآلاف مثل 1,500 أو 25,000
    text = text.replaceAllMapped(
      RegExp(r'\b(\d{1,3}(?:,\d{3})+)(?:\.(\d+))?\b'),
      (m) {
        final whole = m.group(1)!.replaceAll(',', '');
        final dec = m.group(2);
        return dec == null ? whole : '$whole.$dec';
      },
    );

    // 2. معالجة اختصارات الآلاف مثل 1.5k أو 2K
    text = text.replaceAllMapped(
      RegExp(r'\b(\d+(?:\.\d+)?)\s*[kK]\b'),
      (m) {
        final val = (double.tryParse(m.group(1)!) ?? 0) * 1000;
        return _formatNumericToken(val);
      },
    );

    // 3. معالجة الأرقام الكلامية العربية والإنجليزية على مستوى الكلمات
    text = _replaceArabicSpokenNumbers(text);
    text = _replaceEnglishSpokenNumbers(text);
    return text;
  }

  static String _replaceArabicSpokenNumbers(String input) {
    final rawTokens = input.split(RegExp(r'\s+'));
    if (rawTokens.isEmpty) return input;

    final out = <String>[];
    int i = 0;

    while (i < rawTokens.length) {
      // التعامل مع سابقة «بـ» الملتصقة بكلمة رقم مثل «بألف» أو «بميتين» أو «بخمسمية»
      String currentRaw = rawTokens[i];
      String leadingPrefix = '';
      final normProbe = _normWord(currentRaw);

      if (normProbe.startsWith('ب') &&
          normProbe.length > 2 &&
          !_isArabicNumberWord(normProbe) &&
          _isArabicNumberStart(normProbe.substring(1))) {
        leadingPrefix = 'ب ';
        currentRaw = currentRaw.substring(1);
      }

      final parsed = _tryParseArabicNumberAt(
        rawTokens,
        i,
        firstWordOverride: currentRaw,
      );

      if (parsed != null) {
        out.add('$leadingPrefix${_formatNumericToken(parsed.value)}');
        i = parsed.nextIndex;
      } else {
        out.add(rawTokens[i]);
        i++;
      }
    }

    return out.join(' ');
  }

  static _SpokenNumberMatch? _tryParseArabicNumberAt(
    List<String> tokens,
    int startIndex, {
    String? firstWordOverride,
  }) {
    String wordAt(int idx) =>
        _normWord(idx == startIndex && firstWordOverride != null
            ? firstWordOverride
            : tokens[idx]);

    final first = wordAt(startIndex);

    // حالات الكسور الشائعة: «نص ألف» = 500، «ربع ألف» = 250
    if ((first == 'نص' || first == 'نصف' || first == 'ربع') &&
        startIndex + 1 < tokens.length) {
      final next = wordAt(startIndex + 1);
      if (next == 'الف') {
        final val = first == 'ربع' ? 250.0 : 500.0;
        return _SpokenNumberMatch(val, startIndex + 2);
      }
    }

    // رقم عربي + «آلاف/ألف» مثل «3 آلاف» أو «10 الف»
    final numericPrefix = double.tryParse(first);
    if (numericPrefix != null && startIndex + 1 < tokens.length) {
      final next = wordAt(startIndex + 1);
      if (next == 'الف' || next == 'الاف' || next == 'الالف') {
        double total = numericPrefix * 1000;
        int idx = startIndex + 2;
        final tail = _consumeArabicRemainder(tokens, idx);
        total += tail.value;
        idx = tail.nextIndex;
        return _SpokenNumberMatch(total, idx);
      }
    }

    if (!_isArabicNumberStart(first)) return null;

    double total = 0;
    int idx = startIndex;
    bool consumedAny = false;
    bool lastWasThousand = false;

    while (idx < tokens.length) {
      var w = wordAt(idx);
      bool hadConjunction = false;

      if (consumedAny) {
        if (w == 'و') {
          if (idx + 1 >= tokens.length) break;
          final afterW = wordAt(idx + 1);
          if (!_isArabicContinuationWord(afterW)) break;
          idx++;
          w = afterW;
          hadConjunction = true;
        } else if (w.startsWith('و') &&
            w.length > 2 &&
            !_isArabicNumberWord(w) &&
            _isArabicContinuationWord(w.substring(1))) {
          w = w.substring(1);
          hadConjunction = true;
        }
      }

      // «ألف ونص» = 1500، «ألفين ونص» = 2500، «ألف وربع» = 1250
      if (consumedAny && lastWasThousand && (w == 'نص' || w == 'نصف')) {
        total += 500;
        idx++;
        lastWasThousand = false;
        continue;
      }
      if (consumedAny && lastWasThousand && w == 'ربع') {
        total += 250;
        idx++;
        lastWasThousand = false;
        continue;
      }

      // «ثلاثة آلاف» / «عشرة آلاف» / «عشرين ألف»
      if (_arabicUnits.containsKey(w)) {
        final unitVal = _arabicUnits[w]!;
        if (idx + 1 < tokens.length) {
          final peek = wordAt(idx + 1);
          if (peek == 'الف' || peek == 'الاف') {
            total += unitVal * 1000;
            idx += 2;
            consumedAny = true;
            lastWasThousand = true;
            continue;
          }
          if (peek == 'ميه' || peek == 'مايه' || peek == 'مئه' || peek == 'مائه') {
            total += unitVal * 100;
            idx += 2;
            consumedAny = true;
            lastWasThousand = false;
            continue;
          }
        }
        // تجنّب تحويل «واحد» المفردة خارج سياق الأرقام (مثل «شخص واحد» -> نسمح بـ >= 2 أو مركب)
        if (!consumedAny && unitVal < 2 && !hadConjunction) {
          return null;
        }
        total += unitVal;
        idx++;
        consumedAny = true;
        lastWasThousand = false;
        continue;
      }

      if (_arabicThousands.containsKey(w)) {
        total += _arabicThousands[w]!;
        idx++;
        consumedAny = true;
        lastWasThousand = true;
        continue;
      }

      if (_arabicHundreds.containsKey(w)) {
        total += _arabicHundreds[w]!;
        idx++;
        consumedAny = true;
        lastWasThousand = false;
        continue;
      }

      // مثال: «ألف و 500»
      if (consumedAny && hadConjunction) {
        final numVal = double.tryParse(w);
        if (numVal != null && numVal > 0 && numVal < 1000) {
          total += numVal;
          idx++;
          lastWasThousand = false;
          continue;
        }
      }

      break;
    }

    if (!consumedAny || total <= 0) return null;
    return _SpokenNumberMatch(total, idx);
  }

  static _SpokenNumberMatch _consumeArabicRemainder(
    List<String> tokens,
    int idx,
  ) {
    if (idx >= tokens.length) return _SpokenNumberMatch(0, idx);
    var w = _normWord(tokens[idx]);
    int nextIdx = idx;

    if (w == 'و' && idx + 1 < tokens.length) {
      w = _normWord(tokens[idx + 1]);
      nextIdx = idx + 1;
    } else if (w.startsWith('و') && w.length > 2) {
      w = w.substring(1);
    } else {
      return _SpokenNumberMatch(0, idx);
    }

    if (w == 'نص' || w == 'نصف') return _SpokenNumberMatch(500, nextIdx + 1);
    if (w == 'ربع') return _SpokenNumberMatch(250, nextIdx + 1);
    if (_arabicHundreds.containsKey(w)) {
      return _SpokenNumberMatch(_arabicHundreds[w]!, nextIdx + 1);
    }
    final numVal = double.tryParse(w);
    if (numVal != null && numVal > 0 && numVal < 1000) {
      return _SpokenNumberMatch(numVal, nextIdx + 1);
    }
    return _SpokenNumberMatch(0, idx);
  }

  static bool _isArabicNumberStart(String w) =>
      _arabicThousands.containsKey(w) ||
      _arabicHundreds.containsKey(w) ||
      _arabicUnits.containsKey(w) ||
      w == 'نص' ||
      w == 'نصف' ||
      w == 'ربع';

  static bool _isArabicNumberWord(String w) =>
      _arabicThousands.containsKey(w) ||
      _arabicHundreds.containsKey(w) ||
      _arabicUnits.containsKey(w);

  static bool _isArabicContinuationWord(String w) =>
      _isArabicNumberWord(w) ||
      w == 'نص' ||
      w == 'نصف' ||
      w == 'ربع' ||
      RegExp(r'^\d+$').hasMatch(w);

  static String _replaceEnglishSpokenNumbers(String input) {
    final tokens = input.split(RegExp(r'\s+'));
    final out = <String>[];
    int i = 0;

    while (i < tokens.length) {
      final match = _tryParseEnglishNumberAt(tokens, i);
      if (match != null) {
        out.add(_formatNumericToken(match.value));
        i = match.nextIndex;
      } else {
        out.add(tokens[i]);
        i++;
      }
    }
    return out.join(' ');
  }

  static _SpokenNumberMatch? _tryParseEnglishNumberAt(
    List<String> tokens,
    int start,
  ) {
    String clean(int idx) =>
        tokens[idx].toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');

    final first = clean(start);
    if (first == 'a') {
      // «a hundred» / «a thousand» فقط — لا نحول أداة التنكير العادية
      if (start + 1 >= tokens.length) return null;
      final nxt = clean(start + 1);
      if (nxt != 'hundred' && nxt != 'thousand') return null;
    } else if (!_englishNumbers.containsKey(first) &&
        first != 'hundred' &&
        first != 'thousand') {
      return null;
    }

    double total = 0;
    double current = 0;
    int idx = start;
    int wordCount = 0;

    while (idx < tokens.length) {
      final w = clean(idx);
      if (w == 'and' && wordCount > 0 && idx + 1 < tokens.length) {
        final peek = clean(idx + 1);
        if (_englishNumbers.containsKey(peek) ||
            peek == 'hundred' ||
            peek == 'thousand') {
          idx++;
          continue;
        }
        break;
      }

      if (_englishNumbers.containsKey(w)) {
        // تجنب تحويل «one» المفردة في جمل مثل «this one»
        if (wordCount == 0 && w == 'one') {
          if (idx + 1 >= tokens.length) return null;
          final peek = clean(idx + 1);
          if (peek != 'hundred' && peek != 'thousand') return null;
        }
        current += _englishNumbers[w]!;
        wordCount++;
        idx++;
      } else if (w == 'hundred') {
        current = (current == 0 ? 1 : current) * 100;
        wordCount++;
        idx++;
      } else if (w == 'thousand') {
        total += (current == 0 ? 1 : current) * 1000;
        current = 0;
        wordCount++;
        idx++;
      } else {
        break;
      }
    }

    total += current;
    if (wordCount == 0 || total <= 0) return null;
    return _SpokenNumberMatch(total, idx);
  }

  static String _normWord(String raw) {
    var w = raw.toLowerCase().replaceAll(_tashkeelRegex, '');
    w = w
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll(RegExp(r'[،,\.؟\?!:;]+$'), '')
        .replaceAll(RegExp(r'^[،,\.؟\?!:;]+'), '');
    return w;
  }

  static String _formatNumericToken(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }

  // ==================== استخراج التاريخ النسبي ====================

  /// يكتشف التاريخ النسبي في النص (أمس، أول أمس، قبل X أيام، yesterday).
  static DateTime extractRelativeDate(String rawText, {DateTime? now}) {
    final base = now ?? DateTime.now();
    final norm = normalize(rawText);

    if (norm.contains('اول امس') ||
        norm.contains('قبل امس') ||
        norm.contains('اول البارح') ||
        norm.contains('day before yesterday')) {
      return base.subtract(const Duration(days: 2));
    }

    if (RegExp(r'(?:^|\s)(امس|البارح|البارحه|yesterday)(?:$|\s)')
        .hasMatch(norm)) {
      return base.subtract(const Duration(days: 1));
    }

    final arDaysAgo = RegExp(r'قبل\s+(\d+)\s+(?:ايام|يوم)').firstMatch(norm);
    if (arDaysAgo != null) {
      final days = int.tryParse(arDaysAgo.group(1)!) ?? 0;
      if (days > 0 && days <= 90) {
        return base.subtract(Duration(days: days));
      }
    }

    final enDaysAgo = RegExp(r'(\d+)\s+days?\s+ago').firstMatch(norm);
    if (enDaysAgo != null) {
      final days = int.tryParse(enDaysAgo.group(1)!) ?? 0;
      if (days > 0 && days <= 90) {
        return base.subtract(Duration(days: days));
      }
    }

    if (norm.contains('قبل يومين') || norm.contains('من يومين')) {
      return base.subtract(const Duration(days: 2));
    }

    if (norm.contains('الاسبوع الماضي') || norm.contains('last week')) {
      return base.subtract(const Duration(days: 7));
    }

    return base;
  }

  /// يزيل عبارات التاريخ النسبي (مثل «قبل 3 أيام» أو «أمس») قبل استخراج المبالغ
  /// حتى لا يُحسب عدد الأيام كمبلغ مالي بالخطأ.
  static String stripRelativeDatePhrases(String rawText) {
    return rawText
        .replaceAll(
          RegExp(
            r'قبل\s+\d+\s+(?:أيام|ايام|يوم)|'
            r'\b\d+\s+days?\s+ago\b|'
            r'أول\s+أمس|اول\s+امس|قبل\s+أمس|قبل\s+امس|أول\s+البارح|اول\s+البارح|'
            r'قبل\s+يومين|من\s+يومين|الأسبوع\s+الماضي|الاسبوع\s+الماضي|'
            r'(?:^|\s)(?:أمس|امس|البارح|البارحة|البارحه|اليوم|day\s+before\s+yesterday|yesterday|last\s+week|today)(?=$|\s|[،,\.؟\?!])',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(_multiSpaceRegex, ' ')
        .trim();
  }
}

class _SpokenNumberMatch {
  final double value;
  final int nextIndex;

  const _SpokenNumberMatch(this.value, this.nextIndex);
}
