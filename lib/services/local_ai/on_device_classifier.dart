import 'dart:convert';
import 'dart:math' as math;
import '../../models/transaction_model.dart';
import 'financial_text_normalizer.dart';

/// نتيجة تنبؤ من المصنّف المحلي مع درجة الثقة (0.0 إلى 1.0).
class ClassificationResult {
  final String label;
  final double confidence;

  const ClassificationResult({
    required this.label,
    required this.confidence,
  });
}

/// مصنّف Multinomial Naive Bayes محلي خفيف يعتمد على الكلمات وثلاثيات الحروف (char 3-grams).
/// يعمل بالكامل على الجهاز بـ Dart النقي بزمن استجابة < 2ms وحجم ذاكرة لا يتجاوز بضع عشرات كيلوبايت.
class MultinomialNaiveBayes {
  final double alpha;
  final Map<String, Map<String, double>> _featureWeights = {};
  final Map<String, double> _labelTotals = {};
  final Map<String, double> _docCounts = {};
  final Set<String> _vocabulary = {};
  double _totalDocs = 0;

  MultinomialNaiveBayes({this.alpha = 0.5});

  void train(String label, String text, {double weight = 1.0}) {
    final features = FinancialTextNormalizer.extractFeatures(text);
    if (features.isEmpty) return;

    final bucket = _featureWeights.putIfAbsent(label, () => <String, double>{});
    for (final f in features) {
      // نعطي الكلمة الكاملة وزناً أعلى من ثلاثية الحروف لتعزيز الدقة
      final fWeight = f.startsWith('w:')
          ? weight * 2.2
          : (f.startsWith('s:') ? weight * 1.5 : weight * 0.6);
      bucket[f] = (bucket[f] ?? 0) + fWeight;
      _labelTotals[label] = (_labelTotals[label] ?? 0) + fWeight;
      _vocabulary.add(f);
    }
    _docCounts[label] = (_docCounts[label] ?? 0) + weight;
    _totalDocs += weight;
  }

  /// يتنبأ بأفضل فئة مع درجة ثقة معيارية عبر Softmax.
  ClassificationResult? predict(
    String text, {
    Iterable<String>? allowedLabels,
  }) {
    final features = FinancialTextNormalizer.extractFeatures(text);
    if (features.isEmpty || _docCounts.isEmpty) return null;

    final candidates = allowedLabels != null
        ? allowedLabels.where(_docCounts.containsKey).toList()
        : _docCounts.keys.toList();
    if (candidates.isEmpty) return null;

    final vocabSize = math.max(1, _vocabulary.length);
    final logScores = <String, double>{};
    double maxLog = double.negativeInfinity;

    for (final label in candidates) {
      final prior = math.log((_docCounts[label]! + 0.5) / (_totalDocs + 0.5 * candidates.length));
      final denom = (_labelTotals[label] ?? 0) + alpha * vocabSize;
      final weights = _featureWeights[label]!;

      double score = prior;
      int matched = 0;
      for (final f in features) {
        final count = weights[f] ?? 0;
        if (count > 0) matched++;
        score += math.log((count + alpha) / denom);
      }

      // إذا لم تتطابق أي ميزة مع هذه الفئة نخفّض درجتها
      if (matched == 0) score -= 4.0;

      logScores[label] = score;
      if (score > maxLog) maxLog = score;
    }

    // حساب Softmax لاستخراج درجة ثقة مفهومة بين 0 و 1
    double sumExp = 0;
    final expScores = <String, double>{};
    for (final entry in logScores.entries) {
      final v = math.exp(entry.value - maxLog);
      expScores[entry.key] = v;
      sumExp += v;
    }

    String bestLabel = candidates.first;
    double bestProb = -1;
    for (final entry in expScores.entries) {
      final p = sumExp > 0 ? entry.value / sumExp : 0.0;
      if (p > bestProb) {
        bestProb = p;
        bestLabel = entry.key;
      }
    }

    return ClassificationResult(label: bestLabel, confidence: bestProb);
  }
}

/// النوايا المالية المدعومة في محرك رصيدي المحلي الذكي.
enum FinancialIntent {
  monthlySummary,
  topCategories,
  budgetStatus,
  dailyAllowance,
  categorySpending,
  periodSpending,
  biggestExpenses,
  savingAdvice,
  incomeAnalysis,
  balanceCheck,
  debtsOverview,
  greetingOrHelp,
}

/// نموذج تصنيف نوايا الأسئلة المالية المدرّب مسبقاً (عربي يمني/خليجي/فصيح + إنجليزي).
class OnDeviceIntentModel {
  final MultinomialNaiveBayes _nb = MultinomialNaiveBayes(alpha: 0.4);

  OnDeviceIntentModel() {
    _trainBaseCorpus();
  }

  void _trainBaseCorpus() {
    const corpus = <FinancialIntent, List<String>>{
      FinancialIntent.monthlySummary: [
        'حلل مصروفاتي هذا الشهر',
        'ملخص الشهر',
        'كيف وضعي المالي',
        'تقرير مصروفاتي الشهري',
        'كم صرفت هذا الشهر',
        'اجمالي مصروفاتي',
        'احسب مصاريفي الشهرية',
        'نظرة عامة على مصروفي',
        'تقييم وضعي المالي',
        'analyze my spending this month',
        'monthly summary',
        'how am i doing financially',
        'monthly report',
        'total spending this month',
        'financial overview',
      ],
      FinancialIntent.topCategories: [
        'وين أكثر شي تروح فلوسي',
        'وين راحت فلوسي',
        'اكثر تصنيف اصرف عليه',
        'توزيع مصروفاتي حسب الفئات',
        'أعلى فئة صرف',
        'في ايش صرفت فلوسي',
        'ايش اكثر شي اصرف فيه',
        'where does most of my money go',
        'top spending categories',
        'expense breakdown by category',
        'which category costs me most',
      ],
      FinancialIntent.budgetStatus: [
        'كم باقي من ميزانيتي',
        'حالة الميزانية الشهرية',
        'هل تجاوزت الميزانية',
        'هل بتكفيني الميزانية لنهاية الشهر',
        'نسبة استهلاك الميزانية',
        'ميزانيتي هذا الشهر',
        'budget status',
        'how much budget is left',
        'am i over budget',
        'remaining monthly budget',
      ],
      FinancialIntent.dailyAllowance: [
        'كم أقدر أصرف يومياً',
        'كم اصرف باليوم',
        'الحد اليومي للصرف',
        'كم مسموح لي اصرف كل يوم',
        'معدل الصرف اليومي المناسب',
        'كم يبقى لي في اليوم',
        'how much can i spend per day',
        'daily spending limit',
        'daily allowance remaining',
        'safe daily budget',
      ],
      FinancialIntent.categorySpending: [
        'كم صرفت على الأكل',
        'كم دفعت للمواصلات',
        'مصروف الإنترنت هذا الشهر',
        'كم صرف الدراسة',
        'كم صرفت في السكن',
        'إجمالي صرف القهوة',
        'how much did i spend on food',
        'spending on transport',
        'how much for internet',
        'total spent on study',
        'category expenses',
      ],
      FinancialIntent.periodSpending: [
        'كم صرفت اليوم',
        'مصاريف اليوم',
        'كم صرفت أمس',
        'مصاريف امس',
        'كم صرفت هذا الأسبوع',
        'مصروفات آخر أسبوع',
        'how much did i spend today',
        'today expenses',
        'yesterday spending',
        'this week spending',
        'last 7 days expenses',
      ],
      FinancialIntent.biggestExpenses: [
        'أكبر مصروفاتي',
        'أغلى عملية هذا الشهر',
        'أعلى المصاريف',
        'ما هي أكبر ثلاث عمليات',
        'أكبر مبلغ دفعته',
        'biggest expenses',
        'largest transactions',
        'highest spending items',
        'most expensive purchases',
      ],
      FinancialIntent.savingAdvice: [
        'كيف أوفر فلوسي',
        'أعطني نصائح للتوفير',
        'كيف أقلل مصاريفي',
        'نصيحة مالية',
        'كيف أتحكم في الصرف',
        'خطة ادخار وتوفير',
        'tips to save money',
        'how can i save more',
        'financial advice',
        'reduce my expenses',
        'saving tips',
      ],
      FinancialIntent.incomeAnalysis: [
        'كم دخلي هذا الشهر',
        'مصادر الدخل',
        'كم استلمت هذا الشهر',
        'مقارنة بين دخلي ومصروفي',
        'الفرق بين الدخل والمصروف',
        'how much income this month',
        'income vs expense',
        'total income received',
        'compare income and spending',
      ],
      FinancialIntent.balanceCheck: [
        'كم رصيدي الحالي',
        'كم معي فلوس',
        'صافي الرصيد',
        'المبلغ المتبقي عندي',
        'رصيدي كم الآن',
        'what is my balance',
        'current balance',
        'how much money do i have left',
        'net balance',
      ],
      FinancialIntent.debtsOverview: [
        'كم ديوني',
        'كم علي ديون',
        'كم لي عند الناس',
        'السلف والديون',
        'مين له عندي فلوس',
        'ملخص الديون والسلف',
        'what are my debts',
        'how much debt do i owe',
        'who owes me money',
        'loans summary',
      ],
      FinancialIntent.greetingOrHelp: [
        'مرحبا',
        'أهلا',
        'السلام عليكم',
        'هلا',
        'صباح الخير',
        'مساء الخير',
        'كيف أستخدمك',
        'مساعدة',
        'ايش تقدر تسوي',
        'من أنت',
        'hello',
        'hi',
        'hey',
        'help',
        'what can you do',
        'who are you',
      ],
    };

    for (final entry in corpus.entries) {
      for (final sample in entry.value) {
        _nb.train(entry.key.name, sample);
      }
    }
  }

  ClassificationResult predictIntent(String userText) {
    final norm = FinancialTextNormalizer.normalize(userText);

    // قواعد تعزيز عالية الدقة للأسئلة الواضحة جداً
    if (RegExp(r'(?:^|\s)(اليوم|امس|البارح|الاسبوع|today|yesterday|week)(?:$|\s)')
            .hasMatch(norm) &&
        RegExp(r'(كم|صرف|مصاريف|spend|spent|expense)').hasMatch(norm)) {
      return const ClassificationResult(
        label: 'periodSpending',
        confidence: 0.96,
      );
    }

    if (RegExp(r'(يومي|باليوم|كل يوم|في اليوم|per day|daily)').hasMatch(norm) &&
        RegExp(r'(كم|اقدر|اصرف|حد|مسموح|spend|allowance|limit)').hasMatch(norm)) {
      return const ClassificationResult(
        label: 'dailyAllowance',
        confidence: 0.96,
      );
    }

    final result = _nb.predict(userText);
    if (result == null) {
      return const ClassificationResult(
        label: 'greetingOrHelp',
        confidence: 0.3,
      );
    }
    return result;
  }

  FinancialIntent parseIntentEnum(String name) {
    return FinancialIntent.values.firstWhere(
      (e) => e.name == name,
      orElse: () => FinancialIntent.monthlySummary,
    );
  }
}

/// سجل مثال تعلّمه النموذج من المستخدم محلياً.
class LearnedExample {
  final String text;
  final TransactionType type;
  final String category;
  final int count;

  const LearnedExample({
    required this.text,
    required this.type,
    required this.category,
    this.count = 1,
  });

  Map<String, dynamic> toJson() => {
        't': text,
        'y': type.name,
        'c': category,
        'n': count,
      };

  static LearnedExample? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final text = raw['t']?.toString().trim() ?? '';
    final category = raw['c']?.toString().trim() ?? '';
    if (text.isEmpty || category.isEmpty) return null;
    return LearnedExample(
      text: text,
      type: TransactionType.fromString(raw['y']?.toString()),
      category: category,
      count: (raw['n'] as num?)?.toInt().clamp(1, 50) ?? 1,
    );
  }
}

/// نموذج تصنيف التصنيفات ونوع العملية على الجهاز + التعلّم الذاتي المستمر من عمليات المستخدم.
class OnDeviceCategoryModel {
  static const int _maxPersonalExamples = 300;
  static const double _personalLearningWeight = 3.5;

  late MultinomialNaiveBayes _expenseNb;
  late MultinomialNaiveBayes _incomeNb;
  late MultinomialNaiveBayes _typeNb;

  final List<LearnedExample> _personalExamples = [];

  OnDeviceCategoryModel() {
    _rebuildModels();
  }

  int get learnedExamplesCount => _personalExamples.length;

  /// تقدير حجم النموذج والذاكرة الشخصية بالبايت (يبقى دائماً أقل من ~60 كيلوبايت!).
  int get estimatedSizeBytes =>
      28000 + utf8.encode(jsonEncode(exportPersonalMemory())).length;

  void _rebuildModels() {
    _expenseNb = MultinomialNaiveBayes(alpha: 0.45);
    _incomeNb = MultinomialNaiveBayes(alpha: 0.45);
    _typeNb = MultinomialNaiveBayes(alpha: 0.45);

    _trainBaseCorpus();

    for (final ex in _personalExamples) {
      final w = _personalLearningWeight * math.min(ex.count, 5);
      _typeNb.train(ex.type.name, ex.text, weight: w * 0.6);
      if (ex.type == TransactionType.income) {
        _incomeNb.train(ex.category, ex.text, weight: w);
      } else {
        _expenseNb.train(ex.category, ex.text, weight: w);
      }
    }
  }

  void _trainBaseCorpus() {
    const expenseCorpus = <String, List<String>>{
      'أكل': [
        'غداء غدا اتغديت تغديت تغدينا وجبة غداء مطعم',
        'فطور افطرت فطرت فطور الصباح بوفيه بوفية كافتيريا',
        'عشاء عشا اتعشيت تعشيت سحور',
        'قهوة قهوه شاي عصير ماء مويه بارد مشروب نسكافيه كابتشينو',
        'شاورما برجر بيتزا سندويش فلافل طعمية فول فاصوليا سلتة فحسة مندي مظبي زربيان بروست',
        'خبز روتي سوبرماركت بقالة خضار فواكه حليب جبن دجاج لحم سمك حلويات ايسكريم',
        'food lunch dinner breakfast meal restaurant cafe coffee tea juice water snack',
        'burger pizza shawarma sandwich grocery supermarket bakery',
      ],
      'مواصلات': [
        'باص ركبت باص دباب تاكسي مشوار توصيلة أوبر كريم متر اجرة طريق',
        'بنزين بترول ديزل وقود محطة تعبئة زيت سيارة بنشر اصلاح كفر موقف سيارات',
        'تذكرة سفر طيران نقل جماعي حافلة مترو قطار',
        'bus taxi uber ride transport fuel gas petrol parking ticket metro train car',
      ],
      'دراسة': [
        'دراسة جامعة كلية معهد مدرسة محاضرة رسوم دراسية قسط تسجيل اختبار',
        'كتب كتاب ملزمة ملازم طباعة تصوير ورق دفتر دفاتر قلم اقلام قرطاسية مكتبة',
        'دورة كورس تعليم تدريبي اشتراك تعليمي مشروع تخرج بحث',
        'study books book tuition university college print printing stationery pen notebook course exam',
      ],
      'إنترنت': [
        'إنترنت انترنت نت باقة باقه شحن شحنت رصيد كرت كروت يمن موبايل سبأفون يو واي فاي',
        'اشتراك نت راوتر مودم اتصالات مكالمات بيانات فورجي ألياف',
        'internet wifi data mobile recharge airtime sim bundle subscription telecom',
      ],
      'سكن': [
        'سكن إيجار ايجار شقة غرفة سكن طلابي',
        'فاتورة كهرباء طاقة شمسية مياه ماء وايت غاز اسطوانة غاز صيانة سباكة أثاث',
        'rent housing apartment room electricity power water gas utility bill maintenance',
      ],
      'أخرى': [
        'متنوع مصروف عام حلاق صيدلية دواء مستشفى ملابس حذاء عطر هدية ترفيه سينما ألعاب',
        'misc other haircut pharmacy medicine clothes shoes gift entertainment',
      ],
    };

    const incomeCorpus = <String, List<String>>{
      'مصروف والدين': [
        'أبوي أعطاني أمي حولت لي الوالد الوالدة أهلي مصروف شهري مصروف البيت حوالة من الأهل',
        'parents allowance mom dad family pocket money transfer from family',
      ],
      'عمل جزئي': [
        'راتب معاش دوام شغل عمل جزئي مشروع حر تصميم برمجة توصيل طلبات عمولة أجر يومي',
        'salary wage job part time freelance project work commission client payment',
      ],
      'منحة دراسية': [
        'منحة دراسية مكافأة جامعية دعم طلابي كفالة دراسية',
        'scholarship university grant stipend student aid',
      ],
      'جائزة': [
        'جائزة مسابقة هدية عيدية مكافأة فوز بونص',
        'prize gift bonus award contest reward',
      ],
      'أخرى': [
        'دخل إضافي استرداد مبلغ بيع غرض أرباح عائد',
        'other income refund cashback sold item profit',
      ],
    };

    for (final entry in expenseCorpus.entries) {
      for (final sample in entry.value) {
        _expenseNb.train(entry.key, sample);
        _typeNb.train(TransactionType.expense.name, sample);
      }
    }

    for (final entry in incomeCorpus.entries) {
      for (final sample in entry.value) {
        _incomeNb.train(entry.key, sample);
        _typeNb.train(TransactionType.income.name, sample);
      }
    }

    // عبارات إضافية مميزة لتحديد نوع العملية (دخل مقابل مصروف)
    for (final s in const [
      'صرفت دفعت اشتريت شريت حسابي تكلفة فاتورة خسرت طلبت أخذت',
      'spent paid bought purchased cost bill ordered',
    ]) {
      _typeNb.train(TransactionType.expense.name, s, weight: 2.0);
    }
    for (final s in const [
      'استلمت قبضت وصلني حول لي حوّل لي أعطاني اعطاني أرسل لي راتب دخل مكافأة منحة هدية ربح',
      'received earned got salary income allowance bonus gift scholarship refund',
    ]) {
      _typeNb.train(TransactionType.income.name, s, weight: 2.2);
    }
  }

  /// يتعلّم من عملية حفظها أو عدّلها المستخدم ويحفظها ضمن الذاكرة المحلية الخفيفة.
  void learnFromTransaction(TransactionModel tx) {
    final combined = [tx.title, tx.note]
        .where((s) => s.trim().isNotEmpty)
        .join(' ')
        .trim();
    if (combined.isEmpty) return;

    final normKey = FinancialTextNormalizer.normalize(combined);
    if (normKey.length < 2) return;

    final existingIdx = _personalExamples.indexWhere(
      (e) =>
          FinancialTextNormalizer.normalize(e.text) == normKey &&
          e.type == tx.type,
    );

    if (existingIdx != -1) {
      final prev = _personalExamples[existingIdx];
      _personalExamples[existingIdx] = LearnedExample(
        text: combined,
        type: tx.type,
        category: tx.category,
        count: prev.category == tx.category ? math.min(prev.count + 1, 20) : 2,
      );
    } else {
      _personalExamples.add(
        LearnedExample(
          text: combined,
          type: tx.type,
          category: tx.category,
        ),
      );
      if (_personalExamples.length > _maxPersonalExamples) {
        _personalExamples.removeAt(0);
      }
    }

    // تحديث فوري للمصنّف في الذاكرة
    _typeNb.train(tx.type.name, combined, weight: _personalLearningWeight * 0.6);
    if (tx.type == TransactionType.income) {
      _incomeNb.train(tx.category, combined, weight: _personalLearningWeight);
    } else {
      _expenseNb.train(tx.category, combined, weight: _personalLearningWeight);
    }
  }

  /// تحميل الذاكرة الشخصية المحفوظة للمستخدم (إن وجدت).
  void importPersonalMemory(List<dynamic> rawList) {
    _personalExamples.clear();
    for (final item in rawList) {
      final ex = LearnedExample.tryFromJson(item);
      if (ex != null) {
        _personalExamples.add(ex);
      }
    }
    _rebuildModels();
  }

  /// تصدير الذاكرة الشخصية بصيغة JSON مدمجة لحفظها محلياً.
  List<Map<String, dynamic>> exportPersonalMemory() =>
      _personalExamples.map((e) => e.toJson()).toList();

  void resetPersonalMemory() {
    _personalExamples.clear();
    _rebuildModels();
  }

  /// يتنبأ بنوع العملية (دخل أو مصروف) باستخدام المؤشرات اللغوية + المصنّف الإحصائي.
  TransactionType predictType(String text) {
    final norm = FinancialTextNormalizer.normalize(text);
    const strongIncomeCues = [
      'راتب',
      'اعطاني',
      'ارسل لي',
      'حول لي',
      'استلمت',
      'قبضت',
      'مكافاه',
      'منحه',
      'جائزه',
      'عيديه',
      'هديه',
      'ابوي',
      'امي',
      'الوالد',
      'مصروف من',
      'salary',
      'income',
      'received',
      'allowance',
      'bonus',
      'scholarship',
      'earned',
      'refund',
    ];
    if (strongIncomeCues.any((cue) => norm.contains(cue))) {
      return TransactionType.income;
    }

    const strongExpenseCues = [
      'صرفت',
      'دفعت',
      'اشتريت',
      'شريت',
      'اتغديت',
      'تغديت',
      'افطرت',
      'اتعشيت',
      'ركبت',
      'شحنت',
      'فاتوره',
      'ايجار',
      'spent',
      'paid',
      'bought',
      'lunch',
      'dinner',
      'breakfast',
      'bus',
      'taxi',
      'rent',
    ];
    if (strongExpenseCues.any((cue) => norm.contains(cue))) {
      return TransactionType.expense;
    }

    final pred = _typeNb.predict(text);
    if (pred != null &&
        pred.label == TransactionType.income.name &&
        pred.confidence >= 0.65) {
      return TransactionType.income;
    }
    return TransactionType.expense;
  }

  /// يتنبأ بالتصنيف الأنسب مع درجة ثقة، ويدعم التصنيفات المخصصة والتعلّم الشخصي.
  ClassificationResult predictCategory(
    String text, {
    required TransactionType type,
    List<String> availableCategories = const [],
  }) {
    final norm = FinancialTextNormalizer.normalize(text);
    if (norm.isEmpty) {
      return const ClassificationResult(label: 'أخرى', confidence: 0.0);
    }

    // 1. مطابقة مباشرة مع أي تصنيف مخصص (عربي أو إنجليزي) لدى المستخدم
    for (final cat in availableCategories) {
      if (cat == 'أخرى') continue;
      final normCat = FinancialTextNormalizer.normalize(cat);
      if (normCat.length >= 2 && norm.contains(normCat)) {
        return ClassificationResult(label: cat, confidence: 0.96);
      }
    }

    // 2. مطابقة تامة أو شبه تامة مع الذاكرة الشخصية المتعلّمة من المستخدم
    for (final ex in _personalExamples.reversed) {
      if (ex.type != type) continue;
      if (availableCategories.isNotEmpty &&
          !availableCategories.contains(ex.category)) {
        continue;
      }
      final exNorm = FinancialTextNormalizer.normalize(ex.text);
      if (exNorm.length >= 2 && (norm == exNorm || norm.contains(exNorm))) {
        return ClassificationResult(label: ex.category, confidence: 0.95);
      }
    }

    // 3. التصنيف الإحصائي عبر Naive Bayes (الكلمات + ثلاثيات الحروف)
    final model = type == TransactionType.income ? _incomeNb : _expenseNb;
    final allowed = availableCategories.isEmpty ? null : availableCategories;
    final prediction = model.predict(text, allowedLabels: allowed);

    if (prediction != null && prediction.confidence >= 0.36) {
      return prediction;
    }

    final fallback = availableCategories.contains('أخرى')
        ? 'أخرى'
        : (availableCategories.isNotEmpty ? availableCategories.first : 'أخرى');
    return ClassificationResult(label: fallback, confidence: 0.25);
  }
}
