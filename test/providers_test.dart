import 'package:flutter_test/flutter_test.dart';
import 'package:rasidy/data/repositories/app_repository.dart';
import 'package:rasidy/data/repositories/local_storage.dart';
import 'package:rasidy/models/transaction_model.dart';
import 'package:rasidy/providers/auth_provider.dart';
import 'package:rasidy/providers/budget_provider.dart';
import 'package:rasidy/providers/category_provider.dart';
import 'package:rasidy/providers/transaction_provider.dart';

void main() {
  late InMemoryStorage storage;
  late AppRepository repo;

  setUp(() {
    storage = InMemoryStorage();
    repo = AppRepository(storage);
  });

  group('AuthProvider & Multi-Account Isolation', () {
    test('registers, hashes password, logs in case-insensitively, persists',
        () async {
      final auth = AuthProvider(repo);

      final reg = await auth.register(
        name: 'أحمد',
        email: 'Ahmed@Example.com',
        password: 'password123',
      );
      expect(reg.success, isTrue);
      expect(auth.isLoggedIn, isTrue);

      // منع تسجيل بريد مكرر
      final dup = await auth.register(
        name: 'مكرر',
        email: 'ahmed@example.com',
        password: 'password123',
      );
      expect(dup.success, isFalse);

      await auth.logout();
      expect(auth.isLoggedIn, isFalse);

      // كلمة مرور خاطئة
      final wrongPass = await auth.login('ahmed@example.com', 'wrongpass');
      expect(wrongPass.success, isFalse);
      expect(wrongPass.errorMessage, contains('كلمة المرور'));

      // حساب غير موجود
      final unknown = await auth.login('nobody@example.com', 'password123');
      expect(unknown.success, isFalse);
      expect(unknown.errorMessage, contains('لا يوجد حساب'));

      // دخول ناجح ببريد بأحرف مختلفة
      final ok = await auth.login('AHMED@EXAMPLE.COM', 'password123');
      expect(ok.success, isTrue);

      // التحقق من بقاء الجلسة بعد إعادة التشغيل
      final authAfterRestart = AuthProvider(repo);
      expect(authAfterRestart.isLoggedIn, isTrue);
      expect(authAfterRestart.userName, 'أحمد');
    });

    test('isolates user transactions between accounts on logout', () async {
      final txProvider = TransactionProvider(repo);
      txProvider.loadForUser('user_a');
      await txProvider.addTransaction(
        TransactionModel(
          id: 't1',
          title: 'غداء',
          amount: 1500,
          category: 'أكل',
          note: '',
          type: TransactionType.expense,
          date: DateTime(2026, 12, 5),
        ),
      );

      // عند تسجيل خروج المستخدم A وتفريغ الجلسة ثم دخول المستخدم B
      txProvider.reset();
      txProvider.loadForUser('user_b');
      expect(txProvider.transactions, isEmpty);

      // وعند عودة المستخدم A بياناته ما زالت محفوظة
      txProvider.loadForUser('user_a');
      expect(txProvider.transactions.length, 1);
      expect(txProvider.transactions.first.title, 'غداء');
    });
  });

  group('BudgetProvider (Zero-Division NaN Regression)', () {
    test('never returns NaN or Infinity when monthlyBudget is 0', () {
      final budget = BudgetProvider(repo);
      budget.loadForUser('u1');

      expect(budget.monthlyBudget, 0);
      expect(budget.usageRatio(0).isNaN, isFalse);
      expect(budget.usageRatio(0), 0.0);
      expect(budget.usageRatio(5000).isInfinite, isFalse);
      expect(budget.usageRatio(5000), 0.0);
      expect(budget.usagePercent(0).isNaN, isFalse);
      expect(budget.usagePercent(5000), 0.0);
    });

    test('calculates warning, exceeded, and per-category budgets accurately',
        () async {
      final budget = BudgetProvider(repo);
      budget.loadForUser('u1');
      await budget.updateBudget(10000);
      await budget.setCategoryBudget('أكل', 3000);

      expect(budget.usageRatio(8500), closeTo(0.85, 0.001));
      expect(budget.isNearLimit(8500), isTrue);
      expect(budget.isExceeded(8500), isFalse);
      expect(budget.isExceeded(10500), isTrue);
      expect(budget.usagePercent(12000), closeTo(120.0, 0.01));

      // التحقق من الحفظ الدائم
      final reloaded = BudgetProvider(repo);
      reloaded.loadForUser('u1');
      expect(reloaded.monthlyBudget, 10000);
      expect(reloaded.categoryLimits['أكل'], 3000);
    });
  });

  group('TransactionProvider', () {
    test('supports CRUD, undo restore, monthly filtering, and analytics',
        () async {
      final tx = TransactionProvider(repo);
      tx.loadForUser('u1');
      tx.setSelectedMonth(DateTime(2026, 12));

      final decIncome = TransactionModel(
        id: '1',
        title: 'مصروف',
        amount: 20000,
        category: 'مصروف والدين',
        note: 'ديسمبر',
        type: TransactionType.income,
        date: DateTime(2026, 12, 1),
      );
      final decExpense = TransactionModel(
        id: '2',
        title: 'غداء الجامعة',
        amount: 2500,
        category: 'أكل',
        note: 'مطعم الشيباني',
        type: TransactionType.expense,
        date: DateTime(2026, 12, 4),
      );
      final novExpense = TransactionModel(
        id: '3',
        title: 'باص نوفمبر',
        amount: 1000,
        category: 'مواصلات',
        note: '',
        type: TransactionType.expense,
        date: DateTime(2026, 11, 20),
      );

      await tx.addTransaction(decIncome);
      await tx.addTransaction(decExpense);
      await tx.addTransaction(novExpense);

      // الحساب الشهري معزول عن الشهر السابق
      expect(tx.getMonthlyIncome(), 20000);
      expect(tx.getMonthlyExpense(), 2500);
      expect(tx.getMonthlyNet(), 17500);
      // الرصيد الكلي يشمل كل الأشهر
      expect(tx.getBalance(), 16500);

      // البحث في الملاحظة
      tx.setSearchQuery('الشيباني');
      expect(tx.filteredTransactions.length, 1);
      expect(tx.filteredTransactions.first.id, '2');
      tx.clearFilters();

      // التعديل
      await tx.updateTransaction(decExpense.copyWith(amount: 3000));
      expect(tx.getMonthlyExpense(), 3000);

      // الحذف والاسترجاع (Undo)
      final deleted = await tx.deleteTransaction('2');
      expect(deleted, isNotNull);
      expect(tx.getMonthlyExpense(), 0);

      await tx.restoreTransaction(deleted!);
      expect(tx.getMonthlyExpense(), 3000);
    });

    test('exports and imports user JSON backup', () async {
      final tx = TransactionProvider(repo);
      tx.loadForUser('u1');
      await tx.addTransaction(
        TransactionModel(
          id: 'b1',
          title: 'إنترنت',
          amount: 4000,
          category: 'إنترنت',
          note: '',
          type: TransactionType.expense,
          date: DateTime(2026, 12, 2),
        ),
      );

      final backupJson = repo.exportUserBackupJson('u1');
      await repo.clearUserData('u1');
      expect(repo.loadTransactions('u1'), isEmpty);

      final restored = await repo.importUserBackupJson('u1', backupJson);
      expect(restored, isTrue);
      expect(repo.loadTransactions('u1').length, 1);
      expect(repo.loadTransactions('u1').first.amount, 4000);
    });
  });

  group('CategoryProvider (Duplicate & Core Protection)', () {
    test('rejects duplicate names and protects core categories from deletion',
        () async {
      final cats = CategoryProvider(repo);
      cats.loadForUser('u1');

      // منع التكرار (كان يسبب انهيار DropdownButton)
      final dupErr = await cats.addCategory(
        name: 'أكل',
        iconKey: 'restaurant',
        colorValue: 0xFFFF9800,
        description: 'مكرر',
        type: TransactionType.expense,
      );
      expect(dupErr, isNotNull);

      // إضافة تصنيف مخصص صالح
      final addErr = await cats.addCategory(
        name: 'رياضة',
        iconKey: 'fitness_center',
        colorValue: 0xFF2196F3,
        description: 'نادي',
        type: TransactionType.expense,
      );
      expect(addErr, isNull);

      // حماية التصنيفات الأساسية من الحذف
      final coreDeleted = await cats.deleteCategory('exp_food');
      expect(coreDeleted, isFalse);

      // السماح بحذف التصنيف المخصص
      final custom = cats.findByName('رياضة', TransactionType.expense)!;
      final customDeleted = await cats.deleteCategory(custom.id);
      expect(customDeleted, isTrue);
    });
  });
}
