import 'package:flutter_test/flutter_test.dart';
import 'package:rasidy/core/utils/currency_formatter.dart';
import 'package:rasidy/core/utils/date_formatter.dart';
import 'package:rasidy/core/utils/password_hasher.dart';
import 'package:rasidy/core/utils/validators.dart';
import 'package:rasidy/models/transaction_model.dart';
import 'package:rasidy/services/offline_transaction_parser.dart';

void main() {
  group('CurrencyFormatter', () {
    test('normalizes Arabic-Indic and Persian digits', () {
      expect(CurrencyFormatter.normalizeNumerals('١٥٠٠'), '1500');
      expect(CurrencyFormatter.normalizeNumerals('٢٥٠٫٥'), '250.5');
      expect(CurrencyFormatter.normalizeNumerals('۱۲,۳۴۵'), '12345');
    });

    test('parses valid amounts and rejects invalid ones', () {
      expect(CurrencyFormatter.parseAmount('١٥٠٠'), 1500.0);
      expect(CurrencyFormatter.parseAmount('1,250.75'), 1250.75);
      expect(CurrencyFormatter.parseAmount('abc'), isNull);
      expect(CurrencyFormatter.parseAmount(''), isNull);
    });

    test('formats numbers with thousands separators and handles NaN/Inf', () {
      expect(CurrencyFormatter.formatNumber(10000), '10,000');
      expect(CurrencyFormatter.formatNumber(1500.5), '1,500.5');
      expect(CurrencyFormatter.formatNumber(double.nan), '0');
      expect(CurrencyFormatter.formatNumber(double.infinity), '0');
      expect(CurrencyFormatter.format(5000, AppCurrency.yer), '5,000 ر.ي');
      expect(
        CurrencyFormatter.formatSigned(300, AppCurrency.yer, isIncome: false),
        '-300 ر.ي',
      );
    });
  });

  group('DateFormatter', () {
    test('checks same month and formats day groups', () {
      final now = DateTime(2026, 12, 11, 14, 30);
      expect(DateFormatter.isSameMonth(now, DateTime(2026, 12, 1)), isTrue);
      expect(DateFormatter.isSameMonth(now, DateTime(2026, 11, 30)), isFalse);
      expect(DateFormatter.formatDayGroupHeader(now, now: now), 'اليوم');
      expect(
        DateFormatter.formatDayGroupHeader(
          DateTime(2026, 12, 10, 9, 0),
          now: now,
        ),
        'أمس',
      );
      expect(DateFormatter.formatMonthYear(now), 'ديسمبر 2026');
    });
  });

  group('PasswordHasher', () {
    test('hashes password with unique salt and verifies accurately', () {
      final hash1 = PasswordHasher.hashPassword('Secret123');
      final hash2 = PasswordHasher.hashPassword('Secret123');

      expect(hash1, isNot(equals(hash2)));
      expect(PasswordHasher.verifyPassword('Secret123', hash1), isTrue);
      expect(PasswordHasher.verifyPassword('WrongPass', hash1), isFalse);
      expect(PasswordHasher.verifyPassword('Secret123', 'malformed'), isFalse);
    });
  });

  group('AppValidators', () {
    test('validates email, password, name, and Arabic numeral amount', () {
      expect(AppValidators.validateEmail('user@example.com'), isNull);
      expect(AppValidators.validateEmail('invalid-email'), isNotNull);
      expect(AppValidators.validatePassword('123456'), isNull);
      expect(AppValidators.validatePassword('123'), isNotNull);
      expect(AppValidators.validateName('   '), isNotNull);
      expect(AppValidators.validateAmount('٥٠٠'), isNull);
      expect(AppValidators.validateAmount('0'), isNotNull);
      expect(AppValidators.validateAmount('0', allowZero: true), isNull);
    });
  });

  group('OfflineTransactionParser', () {
    test('extracts multiple Arabic transactions from one sentence', () {
      final results = OfflineTransactionParser.parse(
        'اتغديت ب ١٥٠٠ وركبت باص ب 300',
        availableExpenseCategories: const ['أكل', 'مواصلات', 'أخرى'],
      );

      expect(results.length, 2);
      expect(results[0].type, TransactionType.expense);
      expect(results[0].amount, 1500);
      expect(results[0].category, 'أكل');
      expect(results[1].amount, 300);
      expect(results[1].category, 'مواصلات');
    });

    test('detects income from Arabic phrase', () {
      final results = OfflineTransactionParser.parse(
        'أبوي أعطاني 20000 ريال',
        availableIncomeCategories: const ['مصروف والدين', 'أخرى'],
      );

      expect(results.length, 1);
      expect(results.first.type, TransactionType.income);
      expect(results.first.amount, 20000);
      expect(results.first.category, 'مصروف والدين');
    });
  });
}
