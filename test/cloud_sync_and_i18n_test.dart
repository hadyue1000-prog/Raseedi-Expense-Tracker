import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:rasidy/providers/auth_provider.dart';
import 'package:rasidy/providers/budget_provider.dart';
import 'package:rasidy/providers/transaction_provider.dart';
import 'package:rasidy/screens/main_shell_screen.dart';
import 'package:rasidy/screens/settings_screen.dart';
import 'package:rasidy/services/cloud_sync_service.dart';
import 'package:rasidy/services/offline_transaction_parser.dart';

class _FakeCloudSyncService implements CloudSyncService {
  @override
  bool isConfigured = true;

  UserModel? _signedInUser;
  final Map<String, TransactionModel> remoteTxs = {};
  final Map<String, CategoryModel> remoteCats = {};
  final Map<String, DebtModel> remoteDebts = {};
  final Map<String, RecurringRule> remoteRules = {};
  MonthlyBudget? remoteBudget;
  bool signedOutCalled = false;
  bool failNextDelete = false;
  String? lastResetEmail;

  @override
  UserModel? get currentCloudUser => _signedInUser;

  @override
  Future<CloudAuthResult> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    _signedInUser = UserModel(
      id: 'cloud-uid-1',
      name: name,
      email: email,
      role: role,
      isGuest: false,
      isCloudUser: true,
    );
    return CloudAuthResult.ok(_signedInUser);
  }

  @override
  Future<CloudAuthResult> signIn({
    required String email,
    required String password,
  }) async {
    _signedInUser = UserModel(
      id: 'cloud-uid-1',
      name: 'Cloud User',
      email: email,
      role: 'طالب جامعي',
      isGuest: false,
      isCloudUser: true,
    );
    return CloudAuthResult.ok(_signedInUser);
  }

  @override
  Future<CloudAuthResult> sendPasswordResetEmail(String email) async {
    lastResetEmail = email;
    return const CloudAuthResult.ok(null);
  }

  @override
  Future<void> signOut() async {
    signedOutCalled = true;
    _signedInUser = null;
  }

  @override
  Future<void> updateProfile({
    required String userId,
    required String name,
    required String role,
    String? currencyCode,
  }) async {}

  @override
  Future<void> upsertTransaction(String userId, TransactionModel tx) async {
    remoteTxs[tx.id] = tx;
  }

  @override
  Future<void> deleteTransaction(String userId, String txId) async {
    if (failNextDelete) {
      failNextDelete = false;
      throw Exception('offline');
    }
    remoteTxs.remove(txId);
  }

  @override
  Future<void> upsertCategory(String userId, CategoryModel category) async {
    remoteCats[category.id] = category;
  }

  @override
  Future<void> deleteCategory(String userId, String categoryId) async {
    remoteCats.remove(categoryId);
  }

  @override
  Future<void> upsertBudget(String userId, MonthlyBudget budget) async {
    remoteBudget = budget;
  }

  @override
  Future<void> upsertDebt(String userId, DebtModel debt) async {
    remoteDebts[debt.id] = debt;
  }

  @override
  Future<void> deleteDebt(String userId, String debtId) async {
    remoteDebts.remove(debtId);
  }

  @override
  Future<void> upsertRecurringRule(String userId, RecurringRule rule) async {
    remoteRules[rule.id] = rule;
  }

  @override
  Future<void> deleteRecurringRule(String userId, String ruleId) async {
    remoteRules.remove(ruleId);
  }

  @override
  Future<CloudSnapshot> fetchAllUserData(String userId) async {
    return CloudSnapshot(
      transactions: remoteTxs.values.toList(),
      categories: remoteCats.values.toList(),
      budget: remoteBudget,
      debts: remoteDebts.values.toList(),
      recurringRules: remoteRules.values.toList(),
    );
  }

  @override
  Future<void> pushAllUserData(String userId, CloudSnapshot snapshot) async {
    for (final tx in snapshot.transactions) {
      remoteTxs[tx.id] = tx;
    }
    for (final c in snapshot.categories.where((c) => c.isCustom)) {
      remoteCats[c.id] = c;
    }
    for (final d in snapshot.debts) {
      remoteDebts[d.id] = d;
    }
    for (final r in snapshot.recurringRules) {
      remoteRules[r.id] = r;
    }
    if (snapshot.budget != null) {
      remoteBudget = snapshot.budget;
    }
  }
}

void main() {
  late AppRepository repo;
  late _FakeCloudSyncService fakeCloud;

  setUp(() {
    repo = AppRepository(InMemoryStorage());
    fakeCloud = _FakeCloudSyncService();
  });

  group('Cloud Auth & Two-Way Sync', () {
    test('registers, logs in via cloud service, and signs out cleanly',
        () async {
      final auth = AuthProvider(repo, cloudSyncService: fakeCloud);
      expect(auth.isCloudConfigured, isTrue);

      final reg = await auth.register(
        name: 'سالم',
        email: 'salem@example.com',
        password: 'password123',
      );
      expect(reg.success, isTrue);
      expect(auth.isCloudUser, isTrue);
      expect(auth.activeUserId, 'cloud-uid-1');

      await auth.logout();
      expect(fakeCloud.signedOutCalled, isTrue);
      expect(auth.isLoggedIn, isFalse);
    });

    test('syncs transactions and budget locally AND to cloud simultaneously',
        () async {
      final txProvider = TransactionProvider(repo, cloudSyncService: fakeCloud);
      final budgetProvider = BudgetProvider(repo, cloudSyncService: fakeCloud);

      txProvider.loadForUser('cloud-uid-1', cloudSyncEnabled: true);
      budgetProvider.loadForUser('cloud-uid-1', cloudSyncEnabled: true);

      final tx = TransactionModel(
        id: 'tx-sync-1',
        title: 'غداء',
        amount: 2000,
        category: 'أكل',
        note: '',
        type: TransactionType.expense,
        date: DateTime(2026, 12, 10),
      );
      await txProvider.addTransaction(tx);
      await budgetProvider.updateBudget(30000);

      // محفوظ محلياً وسحابياً معاً
      expect(repo.loadTransactions('cloud-uid-1').length, 1);
      expect(fakeCloud.remoteTxs['tx-sync-1']?.amount, 2000);
      expect(fakeCloud.remoteBudget?.overallLimit, 30000);

      // حذف محلي ينعكس على السحابة أيضاً
      await txProvider.deleteTransaction('tx-sync-1');
      expect(fakeCloud.remoteTxs.containsKey('tx-sync-1'), isFalse);
    });

    testWidgets('two-way sync merges local and remote transactions',
        (tester) async {
      await fakeCloud.signIn(email: 'user@test.com', password: 'secret');
      fakeCloud.remoteTxs['remote-1'] = TransactionModel(
        id: 'remote-1',
        title: 'Remote Expense',
        amount: 1200,
        category: 'أكل',
        note: '',
        type: TransactionType.expense,
        date: DateTime.now(),
      );
      await repo.saveTransactions('cloud-uid-1', [
        TransactionModel(
          id: 'local-1',
          title: 'Local Expense',
          amount: 800,
          category: 'مواصلات',
          note: '',
          type: TransactionType.expense,
          date: DateTime.now(),
        ),
      ]);

      late BuildContext capturedContext;
      await tester.pumpWidget(
        RasidiApp(
          repository: repo,
          cloudSyncService: fakeCloud,
          homeOverride: Builder(
            builder: (context) {
              capturedContext = context;
              return const Scaffold(body: SizedBox.shrink());
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      SessionHelper.loadAllForUser(
        capturedContext,
        'cloud-uid-1',
        isCloudUser: true,
      );
      final ok = await SessionHelper.syncWithCloud(capturedContext);
      expect(ok, isTrue);

      final localAfter = repo.loadTransactions('cloud-uid-1');
      expect(localAfter.length, 2);
      expect(fakeCloud.remoteTxs.length, 2);
    });
  });

  group('Bilingual Arabic / English & Settings Cleanup', () {
    test('OfflineTransactionParser parses English multi-transaction input', () {
      final parsed = OfflineTransactionParser.parse(
        'Spent 1500 on lunch and 300 on bus',
      );
      expect(parsed.length, 2);
      expect(parsed[0].amount, 1500);
      expect(parsed[0].category, 'أكل');
      expect(parsed[1].amount, 300);
      expect(parsed[1].category, 'مواصلات');
    });

    testWidgets('switches live between Arabic (RTL) and English (LTR)',
        (tester) async {
      await repo.setLanguageCode('en');
      await tester.pumpWidget(
        RasidiApp(
          repository: repo,
          cloudSyncService: fakeCloud,
          homeOverride: const MainShellScreen(),
        ),
      );
      await tester.pumpAndSettle();

      final dir =
          Directionality.of(tester.element(find.byType(MainShellScreen)));
      expect(dir, TextDirection.ltr);
      expect(find.text('Rasidy'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);
    });

    testWidgets('SettingsScreen has no Development Team section',
        (tester) async {
      await tester.pumpWidget(
        RasidiApp(
          repository: repo,
          cloudSyncService: fakeCloud,
          homeOverride: const SettingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('فريق التطوير'), findsNothing);
      expect(find.textContaining('مهند'), findsNothing);
      expect(find.textContaining('هادي'), findsNothing);
      expect(find.textContaining('محمد عدنان'), findsNothing);
      expect(find.text('المزامنة السحابية'), findsOneWidget);
      expect(find.text('قفل التطبيق (PIN)'), findsOneWidget);
      expect(find.text('العمليات المتكررة'), findsOneWidget);
      expect(find.text('الديون والسلف'), findsOneWidget);
      // لا يوجد أي حقل يطلب من المستخدم إدخال رابط أو مفتاح Supabase
      expect(find.textContaining('Anon Key'), findsNothing);
      expect(find.textContaining('Supabase URL'), findsNothing);
    });
  });
}
