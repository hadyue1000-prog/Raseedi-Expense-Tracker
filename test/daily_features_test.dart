import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rasidy/core/utils/csv_exporter.dart';
import 'package:rasidy/core/utils/currency_formatter.dart';
import 'package:rasidy/core/utils/session_helper.dart';
import 'package:rasidy/data/repositories/app_repository.dart';
import 'package:rasidy/data/repositories/local_storage.dart';
import 'package:rasidy/main.dart';
import 'package:rasidy/models/category_model.dart';
import 'package:rasidy/models/debt_model.dart';
import 'package:rasidy/models/monthly_budget.dart';
import 'package:rasidy/models/recurring_rule.dart';
import 'package:rasidy/models/transaction_model.dart';
import 'package:rasidy/models/user_model.dart';
import 'package:rasidy/providers/ai_assistant_provider.dart';
import 'package:rasidy/providers/auth_provider.dart';
import 'package:rasidy/providers/debt_provider.dart';
import 'package:rasidy/providers/recurring_provider.dart';
import 'package:rasidy/providers/theme_provider.dart';
import 'package:rasidy/providers/transaction_provider.dart';
import 'package:rasidy/screens/debts_screen.dart';
import 'package:rasidy/screens/pin_lock_screen.dart';
import 'package:rasidy/screens/recurring_screen.dart';
import 'package:rasidy/services/cloud_sync_service.dart';

class _MockCloud implements CloudSyncService {
  @override
  bool isConfigured = true;
  UserModel? user;
  final Map<String, TransactionModel> txs = {};
  final Map<String, CategoryModel> cats = {};
  final Map<String, DebtModel> debts = {};
  final Map<String, RecurringRule> rules = {};
  MonthlyBudget? budget;
  bool throwOnDelete = false;
  String? resetEmailRequested;

  @override
  UserModel? get currentCloudUser => user;

  @override
  Future<CloudAuthResult> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    user = UserModel(
      id: 'u-cloud-99',
      name: name,
      email: email,
      role: role,
      isGuest: false,
      isCloudUser: true,
    );
    return CloudAuthResult.ok(user);
  }

  @override
  Future<CloudAuthResult> signIn({
    required String email,
    required String password,
  }) async {
    user = UserModel(
      id: 'u-cloud-99',
      name: 'User',
      email: email,
      role: 'طالب جامعي',
      isGuest: false,
      isCloudUser: true,
    );
    return CloudAuthResult.ok(user);
  }

  @override
  Future<CloudAuthResult> sendPasswordResetEmail(String email) async {
    resetEmailRequested = email;
    return const CloudAuthResult.ok(null);
  }

  @override
  Future<void> signOut() async => user = null;

  @override
  Future<void> updateProfile({
    required String userId,
    required String name,
    required String role,
    String? currencyCode,
  }) async {}

  @override
  Future<void> upsertTransaction(String userId, TransactionModel tx) async =>
      txs[tx.id] = tx;

  @override
  Future<void> deleteTransaction(String userId, String txId) async {
    if (throwOnDelete) throw Exception('offline');
    txs.remove(txId);
  }

  @override
  Future<void> upsertCategory(String userId, CategoryModel c) async =>
      cats[c.id] = c;

  @override
  Future<void> deleteCategory(String userId, String categoryId) async =>
      cats.remove(categoryId);

  @override
  Future<void> upsertBudget(String userId, MonthlyBudget b) async =>
      budget = b;

  @override
  Future<void> upsertDebt(String userId, DebtModel debt) async =>
      debts[debt.id] = debt;

  @override
  Future<void> deleteDebt(String userId, String debtId) async =>
      debts.remove(debtId);

  @override
  Future<void> upsertRecurringRule(String userId, RecurringRule rule) async =>
      rules[rule.id] = rule;

  @override
  Future<void> deleteRecurringRule(String userId, String ruleId) async =>
      rules.remove(ruleId);

  @override
  Future<CloudSnapshot> fetchAllUserData(String userId) async => CloudSnapshot(
        transactions: txs.values.toList(),
        categories: cats.values.toList(),
        budget: budget,
        debts: debts.values.toList(),
        recurringRules: rules.values.toList(),
      );

  @override
  Future<void> pushAllUserData(String userId, CloudSnapshot snapshot) async {
    for (final t in snapshot.transactions) {
      txs[t.id] = t;
    }
    for (final c in snapshot.categories.where((c) => c.isCustom)) {
      cats[c.id] = c;
    }
    for (final d in snapshot.debts) {
      debts[d.id] = d;
    }
    for (final r in snapshot.recurringRules) {
      rules[r.id] = r;
    }
    if (snapshot.budget != null) budget = snapshot.budget;
  }
}

void main() {
  group('Offline Delete Sync Queue (Tombstones)', () {
    testWidgets('deleted transaction offline does NOT resurrect on cloud sync',
        (tester) async {
      final repo = AppRepository(InMemoryStorage());
      final cloud = _MockCloud();
      await cloud.signIn(email: 'a@b.com', password: 'password');

      final tx1 = TransactionModel(
        id: 'tx_del_1',
        title: 'قهوة محذوفة',
        amount: 500,
        category: 'أكل',
        note: '',
        type: TransactionType.expense,
        date: DateTime(2026, 12, 13),
      );
      cloud.txs[tx1.id] = tx1;
      await repo.saveTransactions('u-cloud-99', [tx1]);

      late BuildContext ctx;
      await tester.pumpWidget(
        RasidiApp(
          repository: repo,
          cloudSyncService: cloud,
          homeOverride: Builder(
            builder: (context) {
              ctx = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      SessionHelper.loadAllForUser(ctx, 'u-cloud-99', isCloudUser: true);
      await tester.pumpAndSettle();

      // محاكاة انقطاع الإنترنت أثناء الحذف -> يدخل المعرّف طابور الحذف المؤجل
      cloud.throwOnDelete = true;
      await ctx.read<TransactionProvider>().deleteTransaction(tx1.id);
      expect(repo.loadPendingDeletes('u-cloud-99', 'tx'), contains(tx1.id));

      // عودة الإنترنت والمزامنة -> يُحذف من السحابة ولا يعود أبداً!
      cloud.throwOnDelete = false;
      final ok = await SessionHelper.syncWithCloud(ctx);
      expect(ok, isTrue);
      expect(cloud.txs.containsKey(tx1.id), isFalse);
      expect(repo.loadTransactions('u-cloud-99'), isEmpty);
      expect(repo.loadPendingDeletes('u-cloud-99', 'tx'), isEmpty);
    });
  });

  group('Auth Reset Password & Guest Data Migration', () {
    test('sends password reset email and migrates guest data cleanly', () async {
      final repo = AppRepository(InMemoryStorage());
      final cloud = _MockCloud();
      final auth = AuthProvider(repo, cloudSyncService: cloud);

      final resetRes = await auth.sendPasswordResetEmail('user@rasidy.app');
      expect(resetRes.success, isTrue);
      expect(cloud.resetEmailRequested, 'user@rasidy.app');

      // بيانات سجلها المستخدم كضيف
      await repo.saveTransactions('guest', [
        TransactionModel(
          id: 'g1',
          title: 'غداء ضيف',
          amount: 1500,
          category: 'أكل',
          note: '',
          type: TransactionType.expense,
          date: DateTime(2026, 12, 13),
        ),
      ]);
      await repo.saveDebts('guest', [
        DebtModel(
          id: 'd1',
          personName: 'سالم',
          totalAmount: 5000,
          direction: DebtDirection.owedToMe,
          createdAt: DateTime(2026, 12, 13),
        ),
      ]);

      final loginRes = await auth.login('user@rasidy.app', '123456');
      expect(loginRes.success, isTrue);
      expect(auth.hasGuestDataToMigrate, isTrue);

      final moved = await auth.migrateGuestDataToCurrentUser();
      expect(moved, 2);
      expect(repo.loadTransactions('u-cloud-99').length, 1);
      expect(repo.loadDebts('u-cloud-99').length, 1);
      expect(repo.loadTransactions('guest'), isEmpty);
      expect(auth.hasGuestDataToMigrate, isFalse);
    });
  });

  group('Recurring Transactions', () {
    test('handles month-end dates and auto-processes due rules', () async {
      final repo = AppRepository(InMemoryStorage());
      final txProvider = TransactionProvider(repo);
      final recProvider = RecurringProvider(repo);
      txProvider.loadForUser('u1');
      recProvider.loadForUser('u1');

      // التحقق من عدم انكسار 31 يناير عند الانتقال لفبراير (28 فبراير)
      final jan31 = RecurringRule(
        id: 'r0',
        title: 'إيجار',
        amount: 40000,
        category: 'سكن',
        type: TransactionType.expense,
        frequency: RecurringFrequency.monthly,
        nextDueDate: DateTime(2026, 1, 31),
      );
      final next = jan31.computeNextOccurrence(jan31.nextDueDate);
      expect(next.month, 2);
      expect(next.day, 28);

      await recProvider.addRule(
        title: 'باقة نت شهرية',
        amount: 3000,
        category: 'إنترنت',
        type: TransactionType.expense,
        frequency: RecurringFrequency.monthly,
        nextDueDate: DateTime(2026, 12, 10),
      );

      final generated = await recProvider.processDueRules(
        txProvider,
        now: DateTime(2026, 12, 13),
      );
      expect(generated, 1);
      expect(txProvider.transactions.length, 1);
      expect(txProvider.transactions.first.title, 'باقة نت شهرية');
      expect(recProvider.rules.first.nextDueDate.month, 1);
      expect(recProvider.rules.first.nextDueDate.year, 2027);
    });
  });

  group('Debts & Loans + Local AI Integration', () {
    test('tracks partial payments, settles fully, logs transaction, and answers via Local AI',
        () async {
      final repo = AppRepository(InMemoryStorage());
      final txProvider = TransactionProvider(repo);
      final debtProvider = DebtProvider(repo);
      txProvider.loadForUser('u1');
      debtProvider.loadForUser('u1');

      await debtProvider.addDebt(
        personName: 'محمد',
        totalAmount: 10000,
        direction: DebtDirection.owedToMe,
        note: 'سلفة جامعة',
      );
      expect(debtProvider.totalOwedToMe, 10000);

      // دفعة جزئية 4000 مع تسجيلها تلقائياً كدخل في الرصيد
      await debtProvider.recordPayment(
        debtId: debtProvider.debts.first.id,
        paymentAmount: 4000,
        recordAsTransaction: true,
        transactionProvider: txProvider,
      );
      expect(debtProvider.totalOwedToMe, 6000);
      expect(debtProvider.debts.first.isSettled, isFalse);
      expect(txProvider.getTotalIncome(), 4000);

      // اختبار رد المحرك المحلي على سؤال الديون
      final ai = RasidyLocalAiEngine();
      final reply = ai.respond(
        'كم ديوني؟',
        context: AiFinancialContext(
          currency: AppCurrency.yer,
          isArabic: true,
          selectedMonth: DateTime(2026, 12),
          monthlyIncome: 4000,
          monthlyExpense: 0,
          totalBalance: 4000,
          monthlyBudget: 0,
          spendingByCategory: const {},
          recentTransactions: const [],
          expenseCategories: const ['أكل', 'أخرى'],
          incomeCategories: const ['أخرى'],
          totalOwedToMe: debtProvider.totalOwedToMe,
          totalOwedByMe: debtProvider.totalOwedByMe,
          activeDebtsCount: debtProvider.activeDebts.length,
        ),
      );
      expect(reply.detectedIntent, FinancialIntent.debtsOverview);
      expect(reply.text, contains('6,000'));

      // تسوية باقي المبلغ 6000
      await debtProvider.recordPayment(
        debtId: debtProvider.debts.first.id,
        paymentAmount: 6000,
        recordAsTransaction: true,
        transactionProvider: txProvider,
      );
      expect(debtProvider.debts.first.isSettled, isTrue);
      expect(debtProvider.totalOwedToMe, 0);
      expect(txProvider.getTotalIncome(), 10000);
    });
  });

  group('PIN App Lock & CSV Export & Screens', () {
    test('PIN hashes safely and verifies correctly', () async {
      final repo = AppRepository(InMemoryStorage());
      final theme = ThemeProvider(repo);
      expect(theme.hasPinLock, isFalse);

      await theme.setPinLock('2580');
      expect(theme.hasPinLock, isTrue);
      expect(theme.verifyPin('2580'), isTrue);
      expect(theme.verifyPin('0000'), isFalse);

      await theme.clearPinLock();
      expect(theme.hasPinLock, isFalse);
    });

    test('CsvExporter produces UTF-8 BOM Excel CSV with proper escaping', () {
      final csv = CsvExporter.generateTransactionsCsv(
        [
          TransactionModel(
            id: 'c1',
            title: 'غداء, مطعم "الشيباني"',
            amount: 2500,
            category: 'أكل',
            note: 'ملاحظة',
            type: TransactionType.expense,
            date: DateTime(2026, 12, 13, 14, 30),
          ),
        ],
        currency: AppCurrency.yer,
        isArabic: true,
      );
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv, contains('"غداء, مطعم ""الشيباني"""'));
      expect(csv, contains('-2500.00'));
      expect(csv, contains('إجمالي المصروفات'));
    });

    testWidgets('PinLockScreen setup and Debts/Recurring screens render cleanly',
        (tester) async {
      final repo = AppRepository(InMemoryStorage());
      await tester.pumpWidget(
        RasidiApp(
          repository: repo,
          homeOverride: const PinLockScreen(mode: PinLockMode.setup),
        ),
      );
      await tester.pumpAndSettle();

      // إدخال 1234 ثم تأكيد 1234
      for (final d in ['1', '2', '3', '4', '1', '2', '3', '4']) {
        await tester.tap(find.widgetWithText(OutlinedButton, d));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(repo.hasPinLock, isTrue);

      await tester.pumpWidget(
        RasidiApp(
          key: const ValueKey('debts_app'),
          repository: repo,
          homeOverride: const DebtsScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('الديون والسلف'), findsOneWidget);

      await tester.pumpWidget(
        RasidiApp(
          key: const ValueKey('recurring_app'),
          repository: repo,
          homeOverride: const RecurringScreen(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('العمليات المتكررة'), findsOneWidget);
    });
  });
}
