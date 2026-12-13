import 'dart:math' as math;
import 'dart:ui' show Locale;
import '../../core/l10n/app_localizations.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/date_formatter.dart';
import '../../models/chat_message.dart';
import '../../models/transaction_model.dart';
import '../offline_transaction_parser.dart';
import 'financial_text_normalizer.dart';
import 'on_device_classifier.dart';

/// سياق مالي شامل يُمرّر للمساعد المحلي أو السحابي لإجابات دقيقة دون هلوسة.
class AiFinancialContext {
  final AppCurrency currency;
  final bool isArabic;
  final DateTime selectedMonth;
  final double monthlyIncome;
  final double monthlyExpense;
  final double totalBalance;
  final double monthlyBudget;
  final Map<String, double> spendingByCategory;
  final Map<String, double> categoryBudgets;
  final List<TransactionModel> recentTransactions;
  final List<TransactionModel> allTransactions;
  final List<String> expenseCategories;
  final List<String> incomeCategories;
  final double totalOwedToMe;
  final double totalOwedByMe;
  final int activeDebtsCount;
  final int activeRecurringCount;
  final double recurringMonthlyExpenseTotal;

  const AiFinancialContext({
    required this.currency,
    this.isArabic = true,
    required this.selectedMonth,
    required this.monthlyIncome,
    required this.monthlyExpense,
    required this.totalBalance,
    required this.monthlyBudget,
    required this.spendingByCategory,
    this.categoryBudgets = const {},
    required this.recentTransactions,
    this.allTransactions = const [],
    required this.expenseCategories,
    required this.incomeCategories,
    this.totalOwedToMe = 0,
    this.totalOwedByMe = 0,
    this.activeDebtsCount = 0,
    this.activeRecurringCount = 0,
    this.recurringMonthlyExpenseTotal = 0,
  });
}

/// نتيجة رد محرك رصيدي المحلي الذكي.
class LocalAiReply {
  final String text;
  final List<ParsedTransaction> parsedTransactions;
  final FinancialIntent? detectedIntent;

  const LocalAiReply({
    required this.text,
    this.parsedTransactions = const [],
    this.detectedIntent,
  });
}

/// محرك ذكاء اصطناعي محلي مبني خصيصاً لسياق تطبيق «رصيدي» (حجم < 100 KB، يعمل 100% بدون إنترنت).
///
/// يجمع بين:
/// 1. معالج لغوي عربي/إنجليزي للأرقام الكلامية واللهجة اليومية والتواريخ النسبية.
/// 2. مصنّف تعلّم آلي خفيف (Multinomial Naive Bayes + Char 3-grams) للنوايا والتصنيفات.
/// 3. ذاكرة تعلّم شخصية تتدرّب تلقائياً من عمليات المستخدم وتصنيفاته المخصصة.
/// 4. محرك تحليلات وتوقعات مالية حقيقية بدون هلوسة (حد يومي، توقع نهاية الشهر، نصائح توفير مخصصة).
class RasidyLocalAiEngine {
  final OnDeviceIntentModel _intentModel;
  final OnDeviceCategoryModel _categoryModel;

  RasidyLocalAiEngine({
    OnDeviceIntentModel? intentModel,
    OnDeviceCategoryModel? categoryModel,
  })  : _intentModel = intentModel ?? OnDeviceIntentModel(),
        _categoryModel = categoryModel ?? OnDeviceCategoryModel();

  OnDeviceCategoryModel get categoryModel => _categoryModel;
  int get learnedExamplesCount => _categoryModel.learnedExamplesCount;
  int get estimatedSizeKb =>
      math.max(1, (_categoryModel.estimatedSizeBytes / 1024).ceil());

  void importPersonalMemory(List<dynamic> raw) =>
      _categoryModel.importPersonalMemory(raw);

  List<Map<String, dynamic>> exportPersonalMemory() =>
      _categoryModel.exportPersonalMemory();

  void resetPersonalMemory() => _categoryModel.resetPersonalMemory();

  void learnFromTransaction(TransactionModel tx) =>
      _categoryModel.learnFromTransaction(tx);

  /// اقتراح تصنيف ذكي فوري أثناء كتابة عنوان العملية في شاشة الإضافة.
  ClassificationResult suggestCategory(
    String text, {
    required TransactionType type,
    required List<String> availableCategories,
  }) {
    return _categoryModel.predictCategory(
      text,
      type: type,
      availableCategories: availableCategories,
    );
  }

  /// المعالجة الكاملة لرسالة المستخدم محلياً وإنتاج رد غني ومخصص لسياق التطبيق.
  LocalAiReply respond(
    String rawText, {
    required AiFinancialContext context,
    DateTime? now,
  }) {
    final trimmed = rawText.trim();
    final refNow = now ?? DateTime.now();

    // 1. فحص هل الرسالة سؤال مالي صريح أم تسجيل عملية/عمليات مالية
    if (!_looksLikePureQuestion(trimmed)) {
      final parsed = OfflineTransactionParser.parse(
        trimmed,
        availableExpenseCategories: context.expenseCategories,
        availableIncomeCategories: context.incomeCategories,
        categoryModel: _categoryModel,
        now: refNow,
      );

      if (parsed.isNotEmpty) {
        return LocalAiReply(
          text: _buildParsedReplyText(parsed, context, refNow),
          parsedTransactions: parsed,
        );
      }
    }

    // 2. تصنيف نية السؤال المالي بالمحرك الإحصائي مع حارس صارم ضد الأسئلة خارج النطاق
    final intentPred = _intentModel.predictIntent(trimmed);
    var intent = _intentModel.parseIntentEnum(intentPred.label);

    // لا نوجّه لـ categorySpending إلا إذا كان السؤال مالياً فعلاً ويحمل مؤشر سؤال عن الصرف/الميزانية
    final mentionedCategory =
        intent != FinancialIntent.outOfScope && _hasSpendingQueryCue(trimmed)
            ? _findMentionedCategory(trimmed, context)
            : null;
    if (mentionedCategory != null &&
        intent != FinancialIntent.topCategories &&
        intent != FinancialIntent.biggestExpenses &&
        intent != FinancialIntent.savingAdvice &&
        intent != FinancialIntent.periodSpending) {
      intent = FinancialIntent.categorySpending;
    }

    final replyText = switch (intent) {
      FinancialIntent.monthlySummary => _answerMonthlySummary(context, refNow),
      FinancialIntent.topCategories => _answerTopCategories(context),
      FinancialIntent.budgetStatus => _answerBudgetStatus(context, refNow),
      FinancialIntent.dailyAllowance => _answerDailyAllowance(context, refNow),
      FinancialIntent.categorySpending =>
        _answerCategorySpending(context, mentionedCategory),
      FinancialIntent.periodSpending =>
        _answerPeriodSpending(trimmed, context, refNow),
      FinancialIntent.biggestExpenses => _answerBiggestExpenses(context),
      FinancialIntent.savingAdvice => _answerSavingAdvice(context, refNow),
      FinancialIntent.incomeAnalysis => _answerIncomeAnalysis(context),
      FinancialIntent.balanceCheck => _answerBalanceCheck(context),
      FinancialIntent.debtsOverview => _answerDebtsOverview(context),
      FinancialIntent.recurringOverview => _answerRecurringOverview(context),
      FinancialIntent.greetingOrHelp => _answerGreetingOrHelp(context),
      FinancialIntent.outOfScope => _answerOutOfScope(context),
    };

    return LocalAiReply(
      text: replyText,
      detectedIntent: intent,
    );
  }

  bool _hasSpendingQueryCue(String rawText) {
    final norm = FinancialTextNormalizer.normalize(rawText);
    return RegExp(
      r'(صرف|صرفت|مصاريف|مصروف|دفعت|انفقت|اجمالي|ميزاني|باقي|تفاصيل|كم علي|'
      r'how much|spent|spending|expense|expenses|budget|total|paid)',
      caseSensitive: false,
    ).hasMatch(norm);
  }

  bool _looksLikePureQuestion(String rawText) {
    final norm = FinancialTextNormalizer.normalize(rawText);

    // عبارات أسئلة قد تحتوي على أرقام غير مالية (مثل «أكبر 3 مصروفات» أو «آخر 7 أيام»)
    final hasNonMoneyNumberQuestion = RegExp(
      r'(اكبر|اعلي|اغلي|اخر|اول|top|biggest|largest|last)\s+\d+|'
      r'(اكبر|اعلي)\s+(ثلاث|خمس|عشر)',
    ).hasMatch(norm);
    if (hasNonMoneyNumberQuestion) return true;

    final hasQuestionWord = rawText.contains('؟') ||
        rawText.contains('?') ||
        RegExp(
          r'^(كم|وين|اين|كيف|هل|ما|ايش|ليش|حلل|ملخص|تقرير|how|where|what|analyze|summary|tips|compare)(?:$|\s)',
        ).hasMatch(norm);

    if (!hasQuestionWord) return false;

    // إذا احتوى السؤال على فعل تسجيل واضح مع مبلغ (نادر) نسمح باستخراجه
    final hasLoggingCue = RegExp(
      r'(صرفت\s+ب|دفعت\s+\d|اشتريت|اتغديت|افطرت|اتعشيت|ركبت|شحنت|اعطاني|استلمت|spent\s+\d|paid\s+\d|bought|received\s+\d)',
    ).hasMatch(norm);
    return !hasLoggingCue;
  }

  String _fmt(double amount, AiFinancialContext ctx) =>
      CurrencyFormatter.format(amount, ctx.currency, isArabic: ctx.isArabic);

  String _catLabel(String rawCategory, AiFinancialContext ctx) =>
      AppLocalizations(Locale(ctx.isArabic ? 'ar' : 'en'))
          .localizeCategoryName(rawCategory);

  // ==================== بناء ردود تسجيل العمليات ====================

  String _buildParsedReplyText(
    List<ParsedTransaction> items,
    AiFinancialContext ctx,
    DateTime now,
  ) {
    final totalExpense = items
        .where((i) => i.type == TransactionType.expense)
        .fold<double>(0, (s, i) => s + i.amount);
    final totalIncome = items
        .where((i) => i.type == TransactionType.income)
        .fold<double>(0, (s, i) => s + i.amount);

    final buf = StringBuffer();
    if (ctx.isArabic) {
      if (items.length == 1) {
        final item = items.first;
        final kind = item.type == TransactionType.income ? 'دخل' : 'مصروف';
        buf.write(
          'جهّزت لك عملية **$kind** بمبلغ **${_fmt(item.amount, ctx)}** ضمن تصنيف **${_catLabel(item.category, ctx)}**',
        );
        if (item.date != null) {
          buf.write(
            ' (بتاريخ **${DateFormatter.formatDayGroupHeader(item.date!, now: now, isArabic: true)}**)',
          );
        }
        buf.write('. راجع البطاقة بالأسفل واضغط «حفظ».');
      } else {
        buf.write(
          'تعرّفت على **${items.length} عمليات** محلياً',
        );
        if (totalExpense > 0 && totalIncome > 0) {
          buf.write(
            ' (مصروفات **${_fmt(totalExpense, ctx)}** ودخل **${_fmt(totalIncome, ctx)}**)',
          );
        } else if (totalExpense > 0) {
          buf.write(' بإجمالي مصروفات **${_fmt(totalExpense, ctx)}**');
        } else if (totalIncome > 0) {
          buf.write(' بإجمالي دخل **${_fmt(totalIncome, ctx)}**');
        }
        buf.write('. راجعها واضغط «حفظ» لكل عملية:');
      }

      // تنبيه ذكي فوري بتأثير المصروف على الميزانية الشهرية
      if (totalExpense > 0 && ctx.monthlyBudget > 0) {
        final projected = ctx.monthlyExpense + totalExpense;
        final ratio = (projected / ctx.monthlyBudget) * 100;
        if (ratio >= 100) {
          buf.write(
            '\n\n⚠️ تنبيه: بعد الحفظ سيصل مصروفك الشهري إلى **${ratio.toStringAsFixed(0)}%** من الميزانية (تجاوز بـ ${_fmt(projected - ctx.monthlyBudget, ctx)}).',
          );
        } else if (ratio >= 80) {
          buf.write(
            '\n\n💡 ملاحظة: بعد الحفظ ستصل إلى **${ratio.toStringAsFixed(0)}%** من ميزانية الشهر (المتبقي ${_fmt(ctx.monthlyBudget - projected, ctx)}).',
          );
        }
      }
    } else {
      if (items.length == 1) {
        final item = items.first;
        final kind = item.type == TransactionType.income ? 'income' : 'expense';
        buf.write(
          'Prepared **$kind** of **${_fmt(item.amount, ctx)}** under **${_catLabel(item.category, ctx)}**',
        );
        if (item.date != null) {
          buf.write(
            ' (${DateFormatter.formatDayGroupHeader(item.date!, now: now, isArabic: false)})',
          );
        }
        buf.write('. Review the card below and tap Save.');
      } else {
        buf.write('Detected **${items.length} transactions** locally');
        if (totalExpense > 0) {
          buf.write(' (expenses: **${_fmt(totalExpense, ctx)}**)');
        }
        if (totalIncome > 0) {
          buf.write(' (income: **${_fmt(totalIncome, ctx)}**)');
        }
        buf.write('. Review and tap Save:');
      }

      if (totalExpense > 0 && ctx.monthlyBudget > 0) {
        final projected = ctx.monthlyExpense + totalExpense;
        final ratio = (projected / ctx.monthlyBudget) * 100;
        if (ratio >= 100) {
          buf.write(
            '\n\n⚠️ Heads up: saving this brings monthly spending to **${ratio.toStringAsFixed(0)}%** of your budget.',
          );
        } else if (ratio >= 80) {
          buf.write(
            '\n\n💡 Note: saving this uses **${ratio.toStringAsFixed(0)}%** of your monthly budget (${_fmt(ctx.monthlyBudget - projected, ctx)} left).',
          );
        }
      }
    }

    return buf.toString();
  }

  // ==================== الردود التحليلية الذكية ====================

  String _answerMonthlySummary(AiFinancialContext ctx, DateTime now) {
    final monthLabel = DateFormatter.formatMonthYear(
      ctx.selectedMonth,
      isArabic: ctx.isArabic,
    );
    final net = ctx.monthlyIncome - ctx.monthlyExpense;
    final savingsRate = ctx.monthlyIncome > 0
        ? ((net / ctx.monthlyIncome) * 100).clamp(-999, 100)
        : 0.0;

    final elapsedDays = _elapsedDaysInMonth(ctx.selectedMonth, now);
    final totalDays = _daysInMonth(ctx.selectedMonth);
    final dailyAvg = elapsedDays > 0 ? ctx.monthlyExpense / elapsedDays : 0.0;
    final projectedMonthEnd = dailyAvg * totalDays;

    final topEntry = _sortedCategories(ctx).isNotEmpty
        ? _sortedCategories(ctx).first
        : null;

    if (ctx.isArabic) {
      final buf = StringBuffer()
        ..writeln('📊 **ملخصك المالي لشهر $monthLabel:**')
        ..writeln('• إجمالي الدخل: **${_fmt(ctx.monthlyIncome, ctx)}**')
        ..writeln('• إجمالي المصروفات: **${_fmt(ctx.monthlyExpense, ctx)}**')
        ..writeln(
          '• صافي الشهر: **${net >= 0 ? '+' : '-'}${_fmt(net.abs(), ctx)}**${ctx.monthlyIncome > 0 ? ' (معدل التوفير: ${savingsRate.toStringAsFixed(0)}%)' : ''}',
        )
        ..writeln('• الرصيد الإجمالي: **${_fmt(ctx.totalBalance, ctx)}**');

      if (ctx.monthlyBudget > 0) {
        final pct = (ctx.monthlyExpense / ctx.monthlyBudget) * 100;
        final rem = ctx.monthlyBudget - ctx.monthlyExpense;
        buf.writeln(
          '• الميزانية: استهلكت **${pct.toStringAsFixed(0)}%** (${rem >= 0 ? 'متبقي ${_fmt(rem, ctx)}' : 'تجاوز بـ ${_fmt(rem.abs(), ctx)}'})',
        );
      }

      if (ctx.monthlyExpense > 0) {
        buf.writeln(
          '• متوسط الصرف اليومي: **${_fmt(dailyAvg, ctx)}** (التوقع بنهاية الشهر: **${_fmt(projectedMonthEnd, ctx)}**)',
        );
      }

      if (topEntry != null && ctx.monthlyExpense > 0) {
        final share = (topEntry.value / ctx.monthlyExpense) * 100;
        buf.writeln(
          '\n💡 أكثر فئة استهلاكاً هي **${_catLabel(topEntry.key, ctx)}** بنسبة **${share.toStringAsFixed(0)}%** (${_fmt(topEntry.value, ctx)}).',
        );
      } else {
        buf.writeln('\nلم تسجّل مصروفات في هذا الشهر بعد — اكتب أول مصروف وسأبدأ بتحليله فوراً!');
      }
      return buf.toString().trim();
    } else {
      final buf = StringBuffer()
        ..writeln('📊 **Financial Summary for $monthLabel:**')
        ..writeln('• Income: **${_fmt(ctx.monthlyIncome, ctx)}**')
        ..writeln('• Expenses: **${_fmt(ctx.monthlyExpense, ctx)}**')
        ..writeln(
          '• Monthly Net: **${net >= 0 ? '+' : '-'}${_fmt(net.abs(), ctx)}**${ctx.monthlyIncome > 0 ? ' (Savings rate: ${savingsRate.toStringAsFixed(0)}%)' : ''}',
        )
        ..writeln('• Total Balance: **${_fmt(ctx.totalBalance, ctx)}**');

      if (ctx.monthlyBudget > 0) {
        final pct = (ctx.monthlyExpense / ctx.monthlyBudget) * 100;
        final rem = ctx.monthlyBudget - ctx.monthlyExpense;
        buf.writeln(
          '• Budget: **${pct.toStringAsFixed(0)}%** used (${rem >= 0 ? '${_fmt(rem, ctx)} left' : 'over by ${_fmt(rem.abs(), ctx)}'})',
        );
      }

      if (ctx.monthlyExpense > 0) {
        buf.writeln(
          '• Daily Average: **${_fmt(dailyAvg, ctx)}** (Projected month-end: **${_fmt(projectedMonthEnd, ctx)}**)',
        );
      }

      if (topEntry != null && ctx.monthlyExpense > 0) {
        final share = (topEntry.value / ctx.monthlyExpense) * 100;
        buf.writeln(
          '\n💡 Your top category is **${_catLabel(topEntry.key, ctx)}** at **${share.toStringAsFixed(0)}%** (${_fmt(topEntry.value, ctx)}).',
        );
      }
      return buf.toString().trim();
    }
  }

  String _answerTopCategories(AiFinancialContext ctx) {
    final sorted = _sortedCategories(ctx);
    if (sorted.isEmpty || ctx.monthlyExpense <= 0) {
      return ctx.isArabic
          ? 'لا توجد مصروفات مسجّلة هذا الشهر بعد لتوزيعها حسب التصنيف.'
          : 'No expenses recorded this month yet to break down by category.';
    }

    final buf = StringBuffer();
    buf.writeln(
      ctx.isArabic
          ? '🔎 **أين ذهبت مصروفاتك هذا الشهر؟** (الإجمالي: **${_fmt(ctx.monthlyExpense, ctx)}**)'
          : '🔎 **Where did your money go this month?** (Total: **${_fmt(ctx.monthlyExpense, ctx)}**)',
    );

    for (int i = 0; i < sorted.length && i < 6; i++) {
      final entry = sorted[i];
      final pct = (entry.value / ctx.monthlyExpense) * 100;
      final filled = (pct / 12.5).round().clamp(1, 8);
      final bar = '█' * filled + '░' * (8 - filled);
      buf.writeln(
        '${i + 1}. **${_catLabel(entry.key, ctx)}**: ${_fmt(entry.value, ctx)} (**${pct.toStringAsFixed(0)}%**) $bar',
      );
    }

    final top = sorted.first;
    final topPct = (top.value / ctx.monthlyExpense) * 100;
    if (topPct >= 40) {
      buf.writeln(
        ctx.isArabic
            ? '\n💡 فئة **${_catLabel(top.key, ctx)}** تستحوذ وحدها على **${topPct.toStringAsFixed(0)}%** من مصاريفك — يمكنك وضع سقف خاص لها من شاشة الميزانية.'
            : '\n💡 **${_catLabel(top.key, ctx)}** alone accounts for **${topPct.toStringAsFixed(0)}%** of your spending — consider setting a category budget cap.',
      );
    }
    return buf.toString().trim();
  }

  String _answerBudgetStatus(AiFinancialContext ctx, DateTime now) {
    if (ctx.monthlyBudget <= 0) {
      final suggested = ctx.monthlyIncome > 0
          ? ctx.monthlyIncome * 0.8
          : (ctx.monthlyExpense > 0 ? ctx.monthlyExpense * 1.1 : 0.0);
      if (ctx.isArabic) {
        return suggested > 0
            ? 'لم تقم بتحديد ميزانية شهرية بعد.\n'
                '• مصروفك حتى الآن: **${_fmt(ctx.monthlyExpense, ctx)}**\n'
                '💡 أقترح ضبط ميزانية شهرية بمبلغ **${_fmt(suggested, ctx)}** من شاشة الميزانية لمتابعة صرفك بدقة.'
            : 'لم تقم بتحديد ميزانية شهرية بعد. افتح **الإعدادات ← الميزانية الشهرية** لضبط سقفك الشهري وسأساعدك على مراقبته يومياً.';
      }
      return suggested > 0
          ? 'You have not set a monthly budget yet.\n'
              '• Spent so far: **${_fmt(ctx.monthlyExpense, ctx)}**\n'
              '💡 Suggested budget based on your activity: **${_fmt(suggested, ctx)}**.'
          : 'You have not set a monthly budget yet. Open **Settings → Monthly Budget** to set one.';
    }

    final remaining = ctx.monthlyBudget - ctx.monthlyExpense;
    final pct = (ctx.monthlyExpense / ctx.monthlyBudget) * 100;
    final elapsedDays = _elapsedDaysInMonth(ctx.selectedMonth, now);
    final totalDays = _daysInMonth(ctx.selectedMonth);
    final remainingDays = math.max(1, totalDays - elapsedDays + 1);
    final dailyAvg = elapsedDays > 0 ? ctx.monthlyExpense / elapsedDays : 0.0;
    final projected = dailyAvg * totalDays;

    if (ctx.isArabic) {
      final status = remaining < 0
          ? '🔴 **تجاوزت الميزانية** بـ **${_fmt(remaining.abs(), ctx)}**'
          : (pct >= 80
              ? '🟠 **اقتربت من الحد الأقصى** (استهلكت ${pct.toStringAsFixed(0)}%)'
              : '🟢 **وضع الميزانية آمن** (استهلكت ${pct.toStringAsFixed(0)}%)');
      final forecast = projected > ctx.monthlyBudget
          ? '⚠️ بمعدلك الحالي (**${_fmt(dailyAvg, ctx)}/يوم**) قد تصل إلى **${_fmt(projected, ctx)}** بنهاية الشهر.'
          : '✅ بمعدلك الحالي (**${_fmt(dailyAvg, ctx)}/يوم**) ستُنهي الشهر ضمن الميزانية بفائض متوقع **${_fmt(ctx.monthlyBudget - projected, ctx)}**.';

      return '$status\n'
          '• الميزانية: **${_fmt(ctx.monthlyBudget, ctx)}**\n'
          '• المصروف: **${_fmt(ctx.monthlyExpense, ctx)}**\n'
          '• المتبقي: **${_fmt(math.max(0, remaining), ctx)}** (لـ $remainingDays يوم متبقٍ)\n'
          '$forecast';
    } else {
      final status = remaining < 0
          ? '🔴 **Over Budget** by **${_fmt(remaining.abs(), ctx)}**'
          : (pct >= 80
              ? '🟠 **Nearing Budget Limit** (${pct.toStringAsFixed(0)}% used)'
              : '🟢 **Budget On Track** (${pct.toStringAsFixed(0)}% used)');
      final forecast = projected > ctx.monthlyBudget
          ? '⚠️ At your current pace (**${_fmt(dailyAvg, ctx)}/day**), month-end spending may reach **${_fmt(projected, ctx)}**.'
          : '✅ At **${_fmt(dailyAvg, ctx)}/day**, you are projected to finish under budget by **${_fmt(ctx.monthlyBudget - projected, ctx)}**.';

      return '$status\n'
          '• Budget: **${_fmt(ctx.monthlyBudget, ctx)}**\n'
          '• Spent: **${_fmt(ctx.monthlyExpense, ctx)}**\n'
          '• Remaining: **${_fmt(math.max(0, remaining), ctx)}** ($remainingDays days left)\n'
          '$forecast';
    }
  }

  String _answerDailyAllowance(AiFinancialContext ctx, DateTime now) {
    final totalDays = _daysInMonth(ctx.selectedMonth);
    final elapsedDays = _elapsedDaysInMonth(ctx.selectedMonth, now);
    final remainingDays = math.max(1, totalDays - elapsedDays + 1);
    final baseCap = ctx.monthlyBudget > 0 ? ctx.monthlyBudget : ctx.monthlyIncome;

    if (baseCap <= 0) {
      return ctx.isArabic
          ? 'لحساب الحد اليومي الآمن بدقة، حدّد **ميزانية شهرية** أو سجّل **دخلك لهذا الشهر** أولاً.'
          : 'To calculate a safe daily spending limit, please set a **monthly budget** or log this month\'s **income** first.';
    }

    final remaining = baseCap - ctx.monthlyExpense;
    final capLabelAr = ctx.monthlyBudget > 0 ? 'الميزانية الشهرية' : 'دخلك الشهري';
    final capLabelEn = ctx.monthlyBudget > 0 ? 'monthly budget' : 'monthly income';
    final dailyAvg = elapsedDays > 0 ? ctx.monthlyExpense / elapsedDays : 0.0;

    if (remaining <= 0) {
      return ctx.isArabic
          ? '⚠️ لقد استهلكت **$capLabelAr** بالكامل (${_fmt(ctx.monthlyExpense, ctx)} من ${_fmt(baseCap, ctx)}).\n'
              'يُفضّل التوقف عن المصروفات غير الضرورية خلال الـ **$remainingDays أيام** المتبقية.'
          : '⚠️ You have already used 100% of your **$capLabelEn** (${_fmt(ctx.monthlyExpense, ctx)} of ${_fmt(baseCap, ctx)}).\n'
              'Try to pause non-essential spending for the remaining **$remainingDays days**.';
    }

    final safeDaily = remaining / remainingDays;
    if (ctx.isArabic) {
      final cmp = dailyAvg > safeDaily
          ? '⚠️ معدلك اليومي الحالي (**${_fmt(dailyAvg, ctx)}**) أعلى من الحد الآمن — حاول تقليله قليلاً.'
          : '✅ ممتاز! معدلك اليومي الحالي (**${_fmt(dailyAvg, ctx)}**) ضمن الحد الآمن.';
      return '📅 **الحد اليومي الآمن للصرف:** **${_fmt(safeDaily, ctx)} / يوم**\n'
          '• المبلغ المتبقي من $capLabelAr: **${_fmt(remaining, ctx)}**\n'
          '• الأيام المتبقية في الشهر: **$remainingDays يوم**\n'
          '$cmp';
    } else {
      final cmp = dailyAvg > safeDaily
          ? '⚠️ Your current daily pace (**${_fmt(dailyAvg, ctx)}/day**) is above this safe limit.'
          : '✅ Great job! Your current pace (**${_fmt(dailyAvg, ctx)}/day**) is within the safe limit.';
      return '📅 **Safe Daily Spending Limit:** **${_fmt(safeDaily, ctx)} / day**\n'
          '• Remaining $capLabelEn: **${_fmt(remaining, ctx)}**\n'
          '• Days remaining in month: **$remainingDays**\n'
          '$cmp';
    }
  }

  String _answerCategorySpending(
    AiFinancialContext ctx,
    String? mentionedCategory,
  ) {
    if (mentionedCategory == null) {
      return _answerTopCategories(ctx);
    }

    final spent = ctx.spendingByCategory[mentionedCategory] ?? 0.0;
    final txs = ctx.recentTransactions
        .where(
          (t) =>
              t.type == TransactionType.expense &&
              t.category == mentionedCategory,
        )
        .toList();
    final label = _catLabel(mentionedCategory, ctx);
    final share = ctx.monthlyExpense > 0
        ? (spent / ctx.monthlyExpense) * 100
        : 0.0;
    final avg = txs.isNotEmpty ? spent / txs.length : 0.0;
    final catBudget = ctx.categoryBudgets[mentionedCategory] ?? 0.0;

    if (spent <= 0) {
      return ctx.isArabic
          ? 'لم تسجّل أي مصروفات على تصنيف **$label** خلال هذا الشهر حتى الآن 🎉.'
          : 'You have not spent anything on **$label** this month so far 🎉.';
    }

    final buf = StringBuffer();
    if (ctx.isArabic) {
      buf
        ..writeln('🏷️ **تفاصيل صرفك على «$label» هذا الشهر:**')
        ..writeln('• الإجمالي: **${_fmt(spent, ctx)}** (${share.toStringAsFixed(0)}% من مصروفات الشهر)')
        ..writeln('• عدد العمليات: **${txs.length}** (بمتوسط **${_fmt(avg, ctx)}** للعملية)');
      if (catBudget > 0) {
        final rem = catBudget - spent;
        buf.writeln(
          rem >= 0
              ? '• ميزانية التصنيف: **${_fmt(catBudget, ctx)}** (متبقي **${_fmt(rem, ctx)}**)'
              : '• ⚠️ تجاوزت ميزانية التصنيف (${_fmt(catBudget, ctx)}) بـ **${_fmt(rem.abs(), ctx)}**',
        );
      }
    } else {
      buf
        ..writeln('🏷️ **Your "$label" spending this month:**')
        ..writeln('• Total: **${_fmt(spent, ctx)}** (${share.toStringAsFixed(0)}% of monthly expenses)')
        ..writeln('• Transactions: **${txs.length}** (avg **${_fmt(avg, ctx)}** each)');
      if (catBudget > 0) {
        final rem = catBudget - spent;
        buf.writeln(
          rem >= 0
              ? '• Category budget: **${_fmt(catBudget, ctx)}** (**${_fmt(rem, ctx)}** left)'
              : '• ⚠️ Over category budget (${_fmt(catBudget, ctx)}) by **${_fmt(rem.abs(), ctx)}**',
        );
      }
    }
    return buf.toString().trim();
  }

  String _answerPeriodSpending(
    String rawText,
    AiFinancialContext ctx,
    DateTime now,
  ) {
    final norm = FinancialTextNormalizer.normalize(rawText);
    final pool = ctx.allTransactions.isNotEmpty
        ? ctx.allTransactions
        : ctx.recentTransactions;

    final bool isYesterday =
        RegExp(r'(?:^|\s)(امس|البارح|البارحه|yesterday)(?:$|\s)').hasMatch(norm);
    final bool isWeek =
        RegExp(r'(?:^|\s)(الاسبوع|اسبوع|week|7)(?:$|\s)').hasMatch(norm);

    late final List<TransactionModel> filtered;
    late final String periodAr;
    late final String periodEn;

    if (isYesterday) {
      final y = now.subtract(const Duration(days: 1));
      filtered = pool
          .where((t) =>
              t.type == TransactionType.expense &&
              t.date.year == y.year &&
              t.date.month == y.month &&
              t.date.day == y.day)
          .toList();
      periodAr = 'أمس';
      periodEn = 'yesterday';
    } else if (isWeek) {
      final cutoff = now.subtract(const Duration(days: 7));
      filtered = pool
          .where((t) =>
              t.type == TransactionType.expense && !t.date.isBefore(cutoff))
          .toList();
      periodAr = 'آخر 7 أيام';
      periodEn = 'the last 7 days';
    } else {
      filtered = pool
          .where((t) =>
              t.type == TransactionType.expense &&
              t.date.year == now.year &&
              t.date.month == now.month &&
              t.date.day == now.day)
          .toList();
      periodAr = 'اليوم';
      periodEn = 'today';
    }

    final total = filtered.fold<double>(0, (s, t) => s + t.amount);
    if (filtered.isEmpty) {
      return ctx.isArabic
          ? 'لم تسجّل أي مصروفات خلال **$periodAr** حتى الآن.'
          : 'No expenses recorded for **$periodEn** so far.';
    }

    final buf = StringBuffer();
    if (ctx.isArabic) {
      buf.writeln(
        '🕒 **مصروفات $periodAr:** **${_fmt(total, ctx)}** (${filtered.length} عمليات)',
      );
      for (final tx in filtered.take(5)) {
        buf.writeln(
          '• ${tx.title} (${_catLabel(tx.category, ctx)}): **${_fmt(tx.amount, ctx)}**',
        );
      }
    } else {
      buf.writeln(
        '🕒 **Spending for $periodEn:** **${_fmt(total, ctx)}** (${filtered.length} items)',
      );
      for (final tx in filtered.take(5)) {
        buf.writeln(
          '• ${tx.title} (${_catLabel(tx.category, ctx)}): **${_fmt(tx.amount, ctx)}**',
        );
      }
    }
    return buf.toString().trim();
  }

  String _answerBiggestExpenses(AiFinancialContext ctx) {
    final expenses = ctx.recentTransactions
        .where((t) => t.type == TransactionType.expense)
        .toList()
      ..sort((a, b) => b.amount.compareTo(a.amount));

    if (expenses.isEmpty) {
      return ctx.isArabic
          ? 'لا توجد مصروفات مسجلة هذا الشهر لعرض أكبرها.'
          : 'No expenses recorded this month yet.';
    }

    final buf = StringBuffer();
    buf.writeln(
      ctx.isArabic
          ? '💸 **أكبر مصروفاتك هذا الشهر:**'
          : '💸 **Your Biggest Expenses This Month:**',
    );
    for (int i = 0; i < expenses.length && i < 5; i++) {
      final tx = expenses[i];
      final dateStr = DateFormatter.formatShortDate(
        tx.date,
        isArabic: ctx.isArabic,
      );
      buf.writeln(
        '${i + 1}. **${tx.title}** (${_catLabel(tx.category, ctx)}) — **${_fmt(tx.amount, ctx)}** • $dateStr',
      );
    }
    return buf.toString().trim();
  }

  String _answerSavingAdvice(AiFinancialContext ctx, DateTime now) {
    final sorted = _sortedCategories(ctx);
    final elapsedDays = _elapsedDaysInMonth(ctx.selectedMonth, now);
    final dailyAvg = elapsedDays > 0 ? ctx.monthlyExpense / elapsedDays : 0.0;

    if (ctx.isArabic) {
      final buf = StringBuffer()..writeln('💡 **نصائح توفير مخصّصة لبياناتك:**');
      if (sorted.isNotEmpty) {
        final top = sorted.first;
        final cut20 = top.value * 0.20;
        buf.writeln(
          '1. أعلى فئة صرف لديك هي **${_catLabel(top.key, ctx)}** (**${_fmt(top.value, ctx)}**). لو خفّضتها بنسبة **20%** فقط ستوفّر **${_fmt(cut20, ctx)}** هذا الشهر!',
        );
      } else {
        buf.writeln('1. ابدأ بتسجيل مصروفاتك اليومية فور حدوثها لتكشف التسربات الصغيرة.');
      }

      if (ctx.monthlyIncome > 0) {
        final targetSave = ctx.monthlyIncome * 0.20;
        buf.writeln(
          '2. جرّب قاعدة **50/30/20**: خصّص **${_fmt(targetSave, ctx)}** (20% من دخلك) للادخار بداية الشهر قبل البدء بالصرف.',
        );
      } else {
        buf.writeln('2. سجّل دخلك الشهري واضبط ميزانية لكل فئة (خاصة الأكل والمواصلات).');
      }

      if (dailyAvg > 0) {
        buf.writeln(
          '3. متوسط صرفك اليومي الآن **${_fmt(dailyAvg, ctx)}** — جرّب يوماً واحداً في الأسبوع بدون مصروفات غير أساسية لتوفّر قرابة **${_fmt(dailyAvg * 4, ctx)}** شهرياً.',
        );
      }
      return buf.toString().trim();
    } else {
      final buf = StringBuffer()..writeln('💡 **Personalized Saving Tips:**');
      if (sorted.isNotEmpty) {
        final top = sorted.first;
        final cut20 = top.value * 0.20;
        buf.writeln(
          '1. Your top category is **${_catLabel(top.key, ctx)}** (**${_fmt(top.value, ctx)}**). Trimming it by just **20%** saves **${_fmt(cut20, ctx)}** this month!',
        );
      }
      if (ctx.monthlyIncome > 0) {
        buf.writeln(
          '2. Try the **50/30/20 rule**: set aside **${_fmt(ctx.monthlyIncome * 0.2, ctx)}** (20% of income) before spending.',
        );
      }
      if (dailyAvg > 0) {
        buf.writeln(
          '3. Your daily average is **${_fmt(dailyAvg, ctx)}** — one no-spend day a week can save ~**${_fmt(dailyAvg * 4, ctx)}**/month.',
        );
      }
      return buf.toString().trim();
    }
  }

  String _answerIncomeAnalysis(AiFinancialContext ctx) {
    final net = ctx.monthlyIncome - ctx.monthlyExpense;
    final ratio = ctx.monthlyIncome > 0
        ? (ctx.monthlyExpense / ctx.monthlyIncome) * 100
        : 0.0;

    if (ctx.isArabic) {
      return '💰 **مقارنة الدخل والمصروفات هذا الشهر:**\n'
          '• الدخل: **${_fmt(ctx.monthlyIncome, ctx)}**\n'
          '• المصروفات: **${_fmt(ctx.monthlyExpense, ctx)}**${ctx.monthlyIncome > 0 ? ' (${ratio.toStringAsFixed(0)}% من الدخل)' : ''}\n'
          '• الصافي: **${net >= 0 ? '+' : '-'}${_fmt(net.abs(), ctx)}**\n'
          '${net >= 0 ? '✅ دخلك يغطي مصروفاتك بفائض ممتاز.' : '⚠️ مصروفاتك تجاوزت دخلك هذا الشهر، راجع أعلى الفئات.'}';
    } else {
      return '💰 **Monthly Income vs. Expenses:**\n'
          '• Income: **${_fmt(ctx.monthlyIncome, ctx)}**\n'
          '• Expenses: **${_fmt(ctx.monthlyExpense, ctx)}**${ctx.monthlyIncome > 0 ? ' (${ratio.toStringAsFixed(0)}% of income)' : ''}\n'
          '• Net: **${net >= 0 ? '+' : '-'}${_fmt(net.abs(), ctx)}**\n'
          '${net >= 0 ? '✅ Your income covers your expenses with a positive surplus.' : '⚠️ Expenses exceed income this month — review top categories.'}';
    }
  }

  String _answerBalanceCheck(AiFinancialContext ctx) {
    if (ctx.isArabic) {
      return '💳 **رصيدك الإجمالي الحالي:** **${_fmt(ctx.totalBalance, ctx)}**\n'
          '• دخل هذا الشهر: **${_fmt(ctx.monthlyIncome, ctx)}**\n'
          '• مصروفات هذا الشهر: **${_fmt(ctx.monthlyExpense, ctx)}**';
    } else {
      return '💳 **Your Current Total Balance:** **${_fmt(ctx.totalBalance, ctx)}**\n'
          '• This Month Income: **${_fmt(ctx.monthlyIncome, ctx)}**\n'
          '• This Month Expenses: **${_fmt(ctx.monthlyExpense, ctx)}**';
    }
  }

  String _answerDebtsOverview(AiFinancialContext ctx) {
    if (ctx.activeDebtsCount == 0 &&
        ctx.totalOwedToMe <= 0 &&
        ctx.totalOwedByMe <= 0) {
      return ctx.isArabic
          ? '🎉 ليس لديك أي ديون أو سلف نشطة حالياً! يمكنك إدارتها من شاشة **الديون والسلف**.'
          : '🎉 You have no active debts or loans right now! You can manage them anytime in **Debts & Loans**.';
    }
    final net = ctx.totalOwedToMe - ctx.totalOwedByMe;
    if (ctx.isArabic) {
      return '🤝 **ملخص الديون والسلف النشطة (${ctx.activeDebtsCount}):**\n'
          '• مستحق لك (لـي): **${_fmt(ctx.totalOwedToMe, ctx)}**\n'
          '• مستحق عليك (علـيّ): **${_fmt(ctx.totalOwedByMe, ctx)}**\n'
          '• الصافي: **${net >= 0 ? '+' : '-'}${_fmt(net.abs(), ctx)}**';
    } else {
      return '🤝 **Active Debts & Loans (${ctx.activeDebtsCount}):**\n'
          '• Owed to you: **${_fmt(ctx.totalOwedToMe, ctx)}**\n'
          '• Owed by you: **${_fmt(ctx.totalOwedByMe, ctx)}**\n'
          '• Net position: **${net >= 0 ? '+' : '-'}${_fmt(net.abs(), ctx)}**';
    }
  }

  String _answerRecurringOverview(AiFinancialContext ctx) {
    if (ctx.activeRecurringCount == 0) {
      return ctx.isArabic
          ? 'لا توجد عمليات متكررة مفعّلة حالياً. يمكنك إضافة الإيجار أو الراتب أو الاشتراكات من شاشة **العمليات المتكررة** لتُسجَّل تلقائياً.'
          : 'You have no active recurring rules yet. Add rent, salary, or bills in **Recurring Transactions** to automate them.';
    }
    if (ctx.isArabic) {
      return '🔁 **العمليات المتكررة المفعّلة:** **${ctx.activeRecurringCount}**\n'
          '• إجمالي الالتزامات الشهرية المقدّرة: **${_fmt(ctx.recurringMonthlyExpenseTotal, ctx)}**\n'
          'يمكنك مراجعتها أو تعديل مواعيدها من شاشة **العمليات المتكررة**.';
    } else {
      return '🔁 **Active Recurring Rules:** **${ctx.activeRecurringCount}**\n'
          '• Estimated recurring expenses: **${_fmt(ctx.recurringMonthlyExpenseTotal, ctx)}**\n'
          'Manage schedules anytime from **Recurring Transactions**.';
    }
  }

  String _answerOutOfScope(AiFinancialContext ctx) {
    if (ctx.isArabic) {
      return 'عذراً، هذا السؤال **خارج نطاق اختصاصي** — أنا مساعد مالي محلي مخصّص فقط لبياناتك داخل تطبيق **رصيدي** ولا أجيب على الأسئلة العامة.\n\n'
          'أستطيع مساعدتك بدقة في:\n'
          '• **تسجيل عملية:** «اتغديت بألف وخمسمية وباص بميتين أمس»\n'
          '• **تحليل الشهر والرصيد:** «حلل مصروفاتي هذا الشهر» أو «كم رصيدي؟»\n'
          '• **الميزانية والحد اليومي:** «كم باقي من ميزانيتي؟» أو «كم أقدر أصرف يومياً؟»\n'
          '• **التصنيفات والديون:** «كم صرفت على الأكل؟» أو «كم ديوني؟»';
    } else {
      return 'Sorry, that is **outside my scope** — I am an on-device financial assistant dedicated strictly to your **Rasidy** data and do not answer general-knowledge questions.\n\n'
          'I can accurately help you with:\n'
          '• **Logging transactions:** "Spent five hundred on lunch and 300 on bus yesterday"\n'
          '• **Monthly & balance summary:** "Analyze my spending this month" or "What is my balance?"\n'
          '• **Budget & daily limit:** "How much budget is left?" or "How much can I spend per day?"\n'
          '• **Categories & debts:** "How much did I spend on food?" or "What are my debts?"';
    }
  }

  String _answerGreetingOrHelp(AiFinancialContext ctx) {
    if (ctx.isArabic) {
      return 'أهلاً بك! أنا **محرك رصيدي المحلي الذكي** — أعمل مباشرة على جهازك بدون إنترنت وبحجم خفيف جداً (~$estimatedSizeKb كيلوبايت) وأتعلّم من عملياتك.\n\n'
          'جرّب أن تكتب لي مثلاً:\n'
          '• **تسجيل سريع:** «اتغديت بألف وخمسمية وركبت باص بميتين أمس»\n'
          '• **تحليل الشهر:** «حلل مصروفاتي هذا الشهر»\n'
          '• **الميزانية:** «كم أقدر أصرف يومياً؟» أو «وين راحت فلوسي؟»\n'
          '• **فئة محددة:** «كم صرفت على الأكل؟» أو «كيف أوفر؟»';
    } else {
      return 'Hi! I am **Rasidy Local AI** — running 100% on your device offline (~$estimatedSizeKb KB) and learning from your habits.\n\n'
          'Try asking me:\n'
          '• **Quick log:** "Spent five hundred on lunch and 300 on bus yesterday"\n'
          '• **Monthly insights:** "Analyze my spending this month"\n'
          '• **Budget:** "How much can I spend per day?" or "Where does most of my money go?"\n'
          '• **Category & tips:** "How much did I spend on food?" or "Tips to save money"';
    }
  }

  // ==================== أدوات مساعدة داخلية ====================

  String? _findMentionedCategory(String rawText, AiFinancialContext ctx) {
    final norm = FinancialTextNormalizer.normalize(rawText);
    final allCats = {...ctx.expenseCategories, ...ctx.spendingByCategory.keys};

    // مطابقة مباشرة بالاسم العربي أو الإنجليزي المترجم
    for (final cat in allCats) {
      if (cat == 'أخرى') continue;
      final normAr = FinancialTextNormalizer.normalize(cat);
      final normEn = FinancialTextNormalizer.normalize(
        const AppLocalizations(Locale('en')).localizeCategoryName(cat),
      );
      if ((normAr.length >= 2 && norm.contains(normAr)) ||
          (normEn.length >= 2 && norm.contains(normEn))) {
        return cat;
      }
    }

    // مرادفات سريعة لأشهر الفئات في الأسئلة («مطاعم» -> أكل، «نت» -> إنترنت، «باص» -> مواصلات)
    const synonyms = <String, List<String>>{
      'أكل': ['اكل', 'طعام', 'غداء', 'عشاء', 'فطور', 'مطعم', 'قهوه', 'food', 'meal', 'coffee'],
      'مواصلات': ['باص', 'تاكسي', 'بنزين', 'مشاوير', 'نقل', 'transport', 'bus', 'taxi', 'fuel'],
      'دراسة': ['دراسه', 'كتب', 'جامعه', 'ملازم', 'study', 'books', 'tuition'],
      'إنترنت': ['انترنت', 'نت', 'باقه', 'شحن', 'رصيد', 'internet', 'wifi', 'data'],
      'سكن': ['ايجار', 'كهرباء', 'ماء', 'فواتير', 'rent', 'housing', 'bills'],
    };

    for (final entry in synonyms.entries) {
      if (!allCats.contains(entry.key)) continue;
      if (entry.value.any((syn) => norm.contains(syn))) {
        return entry.key;
      }
    }
    return null;
  }

  List<MapEntry<String, double>> _sortedCategories(AiFinancialContext ctx) {
    final list = ctx.spendingByCategory.entries
        .where((e) => e.value > 0)
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  int _daysInMonth(DateTime month) =>
      DateTime(month.year, month.month + 1, 0).day;

  int _elapsedDaysInMonth(DateTime month, DateTime now) {
    final total = _daysInMonth(month);
    if (month.year == now.year && month.month == now.month) {
      return now.day.clamp(1, total);
    }
    if (DateTime(month.year, month.month).isBefore(DateTime(now.year, now.month))) {
      return total;
    }
    return 1;
  }
}
