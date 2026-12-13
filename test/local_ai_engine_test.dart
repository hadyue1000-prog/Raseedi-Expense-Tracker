import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasidy/core/utils/currency_formatter.dart';
import 'package:rasidy/data/repositories/app_repository.dart';
import 'package:rasidy/data/repositories/local_storage.dart';
import 'package:rasidy/main.dart';
import 'package:rasidy/models/chat_message.dart';
import 'package:rasidy/models/monthly_budget.dart';
import 'package:rasidy/models/transaction_model.dart';
import 'package:rasidy/providers/ai_assistant_provider.dart';
import 'package:rasidy/screens/add_edit_transaction_screen.dart';
import 'package:rasidy/screens/ai_chat_screen.dart';
import 'package:rasidy/services/local_ai/financial_text_normalizer.dart';
import 'package:rasidy/services/local_ai/on_device_classifier.dart';
import 'package:rasidy/services/offline_transaction_parser.dart';

void main() {
  group('FinancialTextNormalizer (Spoken Numbers & Relative Dates)', () {
    test('converts Arabic spoken & dialect numbers accurately', () {
      expect(
        FinancialTextNormalizer.replaceSpokenNumbers('اتغديت بألف وخمسمية وباص بميتين'),
        contains('1500'),
      );
      expect(
        FinancialTextNormalizer.replaceSpokenNumbers('اتغديت بألف وخمسمية وباص بميتين'),
        contains('200'),
      );
      expect(
        FinancialTextNormalizer.replaceSpokenNumbers('ألف ونص بنزين'),
        contains('1500'),
      );
      expect(
        FinancialTextNormalizer.replaceSpokenNumbers('نص ألف قهوة'),
        contains('500'),
      );
      expect(
        FinancialTextNormalizer.replaceSpokenNumbers('أبوي أعطاني عشرين ألف'),
        contains('20000'),
      );
      expect(
        FinancialTextNormalizer.replaceSpokenNumbers('دفعت 1.5k على السكن'),
        contains('1500'),
      );
    });

    test('converts English spoken numbers accurately', () {
      expect(
        FinancialTextNormalizer.replaceSpokenNumbers('Spent five hundred on lunch'),
        contains('500'),
      );
      expect(
        FinancialTextNormalizer.replaceSpokenNumbers('Received two thousand five hundred salary'),
        contains('2500'),
      );
    });

    test('extracts relative dates and strips date numbers before amount parsing', () {
      final now = DateTime(2026, 12, 13, 12, 0);
      final yesterday = FinancialTextNormalizer.extractRelativeDate(
        'اتغديت ب 1500 أمس',
        now: now,
      );
      expect(yesterday.day, 12);

      final threeDaysAgo = FinancialTextNormalizer.extractRelativeDate(
        'دفعت 2500 قبل 3 أيام على الكتب',
        now: now,
      );
      expect(threeDaysAgo.day, 10);

      final parsed = OfflineTransactionParser.parse(
        'دفعت 2500 قبل 3 أيام على الكتب',
        availableExpenseCategories: const ['أكل', 'مواصلات', 'دراسة', 'أخرى'],
        now: now,
      );
      // يجب استخراج عملية واحدة فقط (2500) وعدم اعتبار رقم "3" كمبلغ!
      expect(parsed.length, 1);
      expect(parsed.first.amount, 2500);
      expect(parsed.first.category, 'دراسة');
      expect(parsed.first.date?.day, 10);
    });
  });

  group('OnDeviceCategoryModel (Self-Learning & Footprint)', () {
    test('learns custom user merchants & persists compact memory (< 100 KB)', () {
      final model = OnDeviceCategoryModel();
      expect(model.estimatedSizeBytes, lessThan(100 * 1024));

      final customTx = TransactionModel(
        id: 't_gym',
        title: 'اشتراك النادي الملكي',
        amount: 12000,
        category: 'رياضة',
        note: 'جيم شهري',
        type: TransactionType.expense,
        date: DateTime(2026, 12, 10),
      );
      model.learnFromTransaction(customTx);
      expect(model.learnedExamplesCount, 1);

      // تصدير وإعادة استيراد الذاكرة الشخصية
      final exported = model.exportPersonalMemory();
      final restored = OnDeviceCategoryModel()..importPersonalMemory(exported);

      final prediction = restored.predictCategory(
        'اشتراك النادي الملكي',
        type: TransactionType.expense,
        availableCategories: const ['أكل', 'مواصلات', 'رياضة', 'أخرى'],
      );
      expect(prediction.label, 'رياضة');
      expect(prediction.confidence, greaterThan(0.8));
      expect(restored.estimatedSizeBytes, lessThan(100 * 1024));
    });
  });

  group('RasidyLocalAiEngine (Full Offline Financial Intelligence)', () {
    late RasidyLocalAiEngine engine;
    late AiFinancialContext ctxAr;
    late AiFinancialContext ctxEn;
    final refNow = DateTime(2026, 12, 15, 14, 0);

    setUp(() {
      engine = RasidyLocalAiEngine();
      final txs = [
        TransactionModel(
          id: '1',
          title: 'غداء مطعم الشيباني',
          amount: 5000,
          category: 'أكل',
          note: '',
          type: TransactionType.expense,
          date: DateTime(2026, 12, 15, 13, 0),
        ),
        TransactionModel(
          id: '2',
          title: 'فطور كافتيريا',
          amount: 3000,
          category: 'أكل',
          note: '',
          type: TransactionType.expense,
          date: DateTime(2026, 12, 10, 9, 0),
        ),
        TransactionModel(
          id: '3',
          title: 'باص ومشاوير',
          amount: 4000,
          category: 'مواصلات',
          note: '',
          type: TransactionType.expense,
          date: DateTime(2026, 12, 14, 10, 0),
        ),
      ];

      ctxAr = AiFinancialContext(
        currency: AppCurrency.yer,
        isArabic: true,
        selectedMonth: DateTime(2026, 12),
        monthlyIncome: 50000,
        monthlyExpense: 12000,
        totalBalance: 38000,
        monthlyBudget: 30000,
        spendingByCategory: const {'أكل': 8000, 'مواصلات': 4000},
        categoryBudgets: const {'أكل': 10000},
        recentTransactions: txs,
        allTransactions: txs,
        expenseCategories: const ['أكل', 'مواصلات', 'دراسة', 'إنترنت', 'سكن', 'أخرى'],
        incomeCategories: const ['مصروف والدين', 'عمل جزئي', 'أخرى'],
      );

      ctxEn = AiFinancialContext(
        currency: AppCurrency.usd,
        isArabic: false,
        selectedMonth: DateTime(2026, 12),
        monthlyIncome: 1000,
        monthlyExpense: 300,
        totalBalance: 700,
        monthlyBudget: 600,
        spendingByCategory: const {'أكل': 200, 'مواصلات': 100},
        recentTransactions: txs,
        allTransactions: txs,
        expenseCategories: const ['أكل', 'مواصلات', 'دراسة', 'إنترنت', 'سكن', 'أخرى'],
        incomeCategories: const ['مصروف والدين', 'عمل جزئي', 'أخرى'],
      );
    });

    test('parses multi-transaction Arabic spoken numbers with budget warning', () {
      final reply = engine.respond(
        'اتغديت بألف وخمسمية وركبت باص بميتين أمس',
        context: ctxAr,
        now: refNow,
      );
      expect(reply.parsedTransactions.length, 2);
      expect(reply.parsedTransactions[0].amount, 1500);
      expect(reply.parsedTransactions[0].category, 'أكل');
      expect(reply.parsedTransactions[0].date?.day, 14);
      expect(reply.parsedTransactions[1].amount, 200);
      expect(reply.parsedTransactions[1].category, 'مواصلات');

      // مصروف كبير يتجاوز 80% من الميزانية يطلق تنبيهاً ذكياً فورياً
      final warnReply = engine.respond(
        'دفعت عشرين ألف إيجار سكن',
        context: ctxAr,
        now: refNow,
      );
      expect(warnReply.parsedTransactions.length, 1);
      expect(warnReply.parsedTransactions.first.amount, 20000);
      expect(warnReply.parsedTransactions.first.category, 'سكن');
      expect(warnReply.text, contains('تنبيه'));
    });

    test('answers monthly analysis, daily allowance, top categories, category details, and saving tips', () {
      final summary = engine.respond('حلل مصروفاتي هذا الشهر', context: ctxAr, now: refNow);
      expect(summary.parsedTransactions, isEmpty);
      expect(summary.text, contains('50,000'));
      expect(summary.text, contains('12,000'));
      expect(summary.text, contains('أكل'));

      final daily = engine.respond('كم أقدر أصرف يومياً؟', context: ctxAr, now: refNow);
      expect(daily.detectedIntent, FinancialIntent.dailyAllowance);
      expect(daily.text, contains('18,000')); // المتبقي من الميزانية (30000 - 12000)

      final where = engine.respond('وين أكثر شي تروح فلوسي؟', context: ctxAr, now: refNow);
      expect(where.detectedIntent, FinancialIntent.topCategories);
      expect(where.text, contains('أكل'));
      expect(where.text, contains('8,000'));

      final food = engine.respond('كم صرفت على الأكل؟', context: ctxAr, now: refNow);
      expect(food.detectedIntent, FinancialIntent.categorySpending);
      expect(food.text, contains('8,000'));
      expect(food.text, contains('2,000')); // متبقي ميزانية الأكل (10000 - 8000)

      final today = engine.respond('كم صرفت اليوم؟', context: ctxAr, now: refNow);
      expect(today.detectedIntent, FinancialIntent.periodSpending);
      expect(today.text, contains('5,000'));

      // سؤال يحتوي رقم "3" يجب ألا يُفسَّر كعملية مالية!
      final biggest = engine.respond('ما هي أكبر 3 مصروفات هذا الشهر؟', context: ctxAr, now: refNow);
      expect(biggest.parsedTransactions, isEmpty);
      expect(biggest.detectedIntent, FinancialIntent.biggestExpenses);
      expect(biggest.text, contains('غداء مطعم الشيباني'));

      final tips = engine.respond('كيف أوفر فلوسي؟', context: ctxAr, now: refNow);
      expect(tips.detectedIntent, FinancialIntent.savingAdvice);
      expect(tips.text, contains('1,600')); // 20% من 8,000 أكل

      // English check
      final summaryEn = engine.respond('Analyze my spending this month', context: ctxEn, now: refNow);
      expect(summaryEn.text, contains('1,000'));
      expect(summaryEn.text, contains('Food'));
    });

    test('engine total footprint stays far below 3 MB (< 100 KB)', () {
      expect(engine.estimatedSizeKb, lessThan(100));
    });

    test('ParsedTransaction rejects zero, negative, or non-numeric amounts', () {
      expect(
        ParsedTransaction.tryFromJson({'amount': 0}, fallbackId: '1'),
        isNull,
      );
      expect(
        ParsedTransaction.tryFromJson({'amount': -50}, fallbackId: '2'),
        isNull,
      );
      expect(
        ParsedTransaction.tryFromJson({'amount': 'غير رقم'}, fallbackId: '3'),
        isNull,
      );
      final valid = ParsedTransaction.tryFromJson(
        {'type': 'expense', 'amount': '1500', 'category': 'أكل', 'title': 'غداء'},
        fallbackId: '4',
      );
      expect(valid?.amount, 1500);
    });

    test('AiAssistantProvider persists messages, marks saved, learns, and clears cleanly',
        () async {
      final repo = AppRepository(InMemoryStorage());
      final provider = AiAssistantProvider(repo);
      provider.loadForUser('u1');

      await provider.sendMessage(
        'اتغديت بألف وخمسمية',
        financialContext: ctxAr,
      );
      expect(provider.messages.last.parsedTransactions.length, 1);

      final msgId = provider.messages.last.id;
      final parsedId = provider.messages.last.parsedTransactions.first.id;
      await provider.markTransactionAsSaved(
        messageId: msgId,
        parsedTransactionId: parsedId,
      );
      expect(provider.messages.last.parsedTransactions.first.isSaved, isTrue);

      await provider.learnFromTransaction(
        TransactionModel(
          id: 'tx_learn',
          title: 'بوفية السعادة',
          amount: 1200,
          category: 'أكل',
          note: '',
          type: TransactionType.expense,
          date: DateTime(2026, 12, 13),
        ),
      );
      expect(provider.learnedExamplesCount, 1);

      await provider.clearChat();
      expect(provider.messages.length, 1); // رسالة الترحيب فقط
    });
  });

  group('Local AI UI Integration', () {
    testWidgets('AiChatScreen answers financial questions 100% locally offline',
        (tester) async {
      final repo = AppRepository(InMemoryStorage());
      await repo.saveBudget('guest', const MonthlyBudget(overallLimit: 30000));
      await repo.saveTransactions('guest', [
        TransactionModel(
          id: 'tx1',
          title: 'غداء',
          amount: 6000,
          category: 'أكل',
          note: '',
          type: TransactionType.expense,
          date: DateTime.now(),
        ),
      ]);

      await tester.pumpWidget(
        RasidiApp(
          repository: repo,
          homeOverride: const AiChatScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // شريط حالة المحرك المحلي يظهر بوضوح
      expect(find.textContaining('محرك رصيدي المحلي'), findsWidgets);

      await tester.enterText(find.byType(TextField), 'كم أقدر أصرف يومياً؟');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();

      expect(find.textContaining('الحد اليومي الآمن'), findsOneWidget);
    });

    testWidgets('AddEditTransactionScreen shows smart local AI category suggestion',
        (tester) async {
      final repo = AppRepository(InMemoryStorage());
      await tester.pumpWidget(
        RasidiApp(
          repository: repo,
          homeOverride: const AddEditTransactionScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // العنوان «باص الجامعة» بينما التصنيف الافتراضي «أكل» -> يظهر اقتراح ذكي لـ «مواصلات»
      final titleField = find.byType(TextFormField).at(1);
      await tester.enterText(titleField, 'باص الجامعة');
      await tester.pumpAndSettle();

      expect(find.text('اقتراح ذكي: مواصلات'), findsOneWidget);
    });
  });
}
