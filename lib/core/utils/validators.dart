import 'currency_formatter.dart';

/// قواعد التحقق الموحّدة للنماذج في التطبيق.
class AppValidators {
  AppValidators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );

  static String? validateName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'يرجى إدخال الاسم';
    if (trimmed.length < 2) return 'الاسم يجب أن يكون حرفين على الأقل';
    return null;
  }

  static String? validateEmail(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'يرجى إدخال البريد الإلكتروني';
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'صيغة البريد الإلكتروني غير صحيحة';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'يرجى إدخال كلمة المرور';
    if (text.length < 6) {
      return 'كلمة المرور يجب أن تكون 6 أحرف على الأقل';
    }
    return null;
  }

  static String? validateAmount(String? value, {bool allowZero = false}) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'يرجى إدخال المبلغ';
    final parsed = CurrencyFormatter.parseAmount(trimmed);
    if (parsed == null) return 'يرجى إدخال رقم صحيح';
    if (allowZero ? parsed < 0 : parsed <= 0) {
      return allowZero
          ? 'لا يمكن أن يكون المبلغ سالباً'
          : 'المبلغ يجب أن يكون أكبر من صفر';
    }
    if (parsed > 1e12) return 'المبلغ كبير جداً';
    return null;
  }

  static String? validateRequired(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return 'يرجى إدخال $fieldName';
    }
    return null;
  }
}
