import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rasidy/data/repositories/app_repository.dart';
import 'package:rasidy/data/repositories/local_storage.dart';
import 'package:rasidy/main.dart';
import 'package:rasidy/models/transaction_model.dart';
import 'package:rasidy/screens/add_edit_transaction_screen.dart';
import 'package:rasidy/screens/budget_screen.dart';
import 'package:rasidy/screens/login_screen.dart';
import 'package:rasidy/screens/main_shell_screen.dart';
import 'package:rasidy/screens/register_screen.dart';
import 'package:rasidy/screens/splash_screen.dart';
import 'package:rasidy/screens/transactions_screen.dart';

void main() {
  late AppRepository repo;

  setUp(() {
    repo = AppRepository(InMemoryStorage());
  });

  testWidgets('SplashScreen navigates to Onboarding without pending timers',
      (tester) async {
    await tester.pumpWidget(
      RasidiApp(
        repository: repo,
        homeOverride: const SplashScreen(duration: Duration(milliseconds: 50)),
      ),
    );

    expect(find.text('رصيدي'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 60));
    await tester.pumpAndSettle();

    expect(find.text('مرحباً بك في رصيدي'), findsOneWidget);
  });

  testWidgets('BudgetScreen with 0 budget never renders NaN', (tester) async {
    await tester.pumpWidget(
      RasidiApp(
        repository: repo,
        homeOverride: const BudgetScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('NaN'), findsNothing);
    expect(find.text('لم تقم بتحديد ميزانية شهرية بعد'), findsOneWidget);
  });

  testWidgets('LoginScreen validates empty fields via Form', (tester) async {
    await tester.pumpWidget(
      RasidiApp(
        repository: repo,
        homeOverride: const LoginScreen(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ElevatedButton, 'تسجيل الدخول'));
    await tester.pump();

    expect(find.text('يرجى إدخال البريد الإلكتروني'), findsOneWidget);
    expect(find.text('يرجى إدخال كلمة المرور'), findsOneWidget);
  });

  testWidgets('AddEditTransactionScreen accepts Arabic numerals',
      (tester) async {
    await tester.pumpWidget(
      RasidiApp(
        repository: repo,
        homeOverride: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AddEditTransactionScreen(),
                    ),
                  );
                },
                child: const Text('فتح الإضافة'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('فتح الإضافة'));
    await tester.pumpAndSettle();

    final amountField = find.byType(TextFormField).first;
    await tester.enterText(amountField, '١٥٠٠');

    final saveBtn = find.text('حفظ المصروف');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('يرجى إدخال رقم صحيح'), findsNothing);
    expect(find.text('تم حفظ المصروف بنجاح'), findsOneWidget);

    final saved = repo.loadTransactions('guest');
    expect(saved.length, 1);
    expect(saved.first.amount, 1500.0);
  });

  testWidgets('MainShellScreen switches tabs cleanly in RTL', (tester) async {
    await tester.pumpWidget(
      RasidiApp(
        repository: repo,
        homeOverride: const MainShellScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // التحقق من تفعيل اتجاه RTL عالمياً
    final dir = Directionality.of(tester.element(find.byType(MainShellScreen)));
    expect(dir, TextDirection.rtl);

    await tester.tap(find.text('العمليات'));
    await tester.pumpAndSettle();
    expect(find.text('العمليات المالية'), findsOneWidget);

    await tester.tap(find.text('الإحصائيات'));
    await tester.pumpAndSettle();
    expect(find.text('الإحصائيات والتقارير'), findsOneWidget);

    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.text('المزامنة السحابية (Supabase)'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('اللغة'), findsOneWidget);
  });

  testWidgets('RegisterScreen respects Dark Mode (no hardcoded white Scaffold)',
      (tester) async {
    await repo.setThemeModeName('dark');
    await tester.pumpWidget(
      RasidiApp(
        repository: repo,
        homeOverride: const RegisterScreen(),
      ),
    );
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, isNot(equals(Colors.white)));
  });

  testWidgets('TransactionsScreen swipe-to-delete Dismissible works with Undo',
      (tester) async {
    await repo.saveTransactions('guest', [
      TransactionModel(
        id: 'tx_swipe_1',
        title: 'قهوة الصباح',
        amount: 500,
        category: 'أكل',
        note: '',
        type: TransactionType.expense,
        date: DateTime.now(),
      ),
    ]);

    await tester.pumpWidget(
      RasidiApp(
        repository: repo,
        homeOverride: const MainShellScreen(initialIndex: 1),
      ),
    );
    // تحميل بيانات الضيف
    await tester.pumpAndSettle();

    // التحقق من عدم ظهور خطأ Dismissible عند السحب للحذف بعد إضافة عملية مباشرة
    await tester.tap(find.text('عملية جديدة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '500');
    await tester.enterText(find.byType(TextFormField).at(1), 'قهوة المساء');
    final saveBtn = find.text('حفظ المصروف');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.byType(TransactionsScreen), findsOneWidget);
    expect(find.text('قهوة المساء'), findsOneWidget);

    // السحب للحذف (في RTL اتجاه endToStart هو من اليسار لليمين)
    await tester.drag(find.text('قهوة المساء'), const Offset(500, 0));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('قهوة المساء'), findsNothing);
    expect(find.text('تراجع'), findsOneWidget);

    // الضغط على تراجع لاستعادة العملية
    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(find.text('قهوة المساء'), findsOneWidget);
  });
}
