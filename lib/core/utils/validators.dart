import 'currency_formatter.dart';

/// قواعد التحقق الموحّدة للنماذج (ثنائية اللغة عربي/إنجليزي).
class AppValidators {
  AppValidators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );

  static String? validateName(String? value, {bool isArabic = true}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return isArabic ? 'يرجى إدخال الاسم' : 'Please enter your name';
    }
    if (trimmed.length < 2) {
      return isArabic
          ? 'الاسم يجب أن يكون حرفين على الأقل'
          : 'Name must be at least 2 characters';
    }
    return null;
  }

  static String? validateEmail(String? value, {bool isArabic = true}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return isArabic
          ? 'يرجى إدخال البريد الإلكتروني'
          : 'Please enter your email';
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return isArabic
          ? 'صيغة البريد الإلكتروني غير صحيحة'
          : 'Invalid email format';
    }
    return null;
  }

  static String? validatePassword(String? value, {bool isArabic = true}) {
    final text = value ?? '';
    if (text.isEmpty) {
      return isArabic
          ? 'يرجى إدخال كلمة المرور'
          : 'Please enter your password';
    }
    if (text.length < 6) {
      return isArabic
          ? 'كلمة المرور يجب أن تكون 6 أحرف على الأقل'
          : 'Password must be at least 6 characters';
    }
    return null;
  }

  static String? validateAmount(
    String? value, {
    bool allowZero = false,
    bool isArabic = true,
  }) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return isArabic ? 'يرجى إدخال المبلغ' : 'Please enter an amount';
    }
    final parsed = CurrencyFormatter.parseAmount(trimmed);
    if (parsed == null) {
      return isArabic ? 'يرجى إدخال رقم صحيح' : 'Please enter a valid number';
    }
    if (allowZero ? parsed < 0 : parsed <= 0) {
      if (allowZero) {
        return isArabic
            ? 'لا يمكن أن يكون المبلغ سالباً'
            : 'Amount cannot be negative';
      }
      return isArabic
          ? 'المبلغ يجب أن يكون أكبر من صفر'
          : 'Amount must be greater than zero';
    }
    if (parsed > 1e12) {
      return isArabic ? 'المبلغ كبير جداً' : 'Amount is too large';
    }
    return null;
  }
}
