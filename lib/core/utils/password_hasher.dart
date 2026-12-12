import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

/// تجزئة كلمات المرور محلياً باستخدام SHA-256 مع Salt فريد لكل حساب.
class PasswordHasher {
  PasswordHasher._();

  static const _uuid = Uuid();

  static String hashPassword(String plainPassword, {String? salt}) {
    final effectiveSalt = salt ?? _uuid.v4().replaceAll('-', '');
    final digest = _computeDigest(plainPassword, effectiveSalt);
    return '$effectiveSalt:$digest';
  }

  static bool verifyPassword(String plainPassword, String storedHash) {
    final parts = storedHash.split(':');
    if (parts.length != 2) return false;
    final salt = parts[0];
    final expectedDigest = parts[1];
    final actualDigest = _computeDigest(plainPassword, salt);
    return _constantTimeEquals(actualDigest, expectedDigest);
  }

  static String _computeDigest(String password, String salt) {
    // تطبيق عدة دورات لتقليل فرص التخمين السريع
    List<int> bytes = utf8.encode('$salt::$password');
    for (int i = 0; i < 1000; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return sha256.convert(bytes).toString();
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    int result = 0;
    for (int i = 0; i < a.length; i++) {
      result |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return result == 0;
  }
}
