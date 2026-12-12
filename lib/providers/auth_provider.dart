import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../core/utils/password_hasher.dart';
import '../data/repositories/app_repository.dart';
import '../models/user_model.dart';

class AuthResult {
  final bool success;
  final String? errorMessage;

  const AuthResult.ok()
      : success = true,
        errorMessage = null;

  const AuthResult.error(this.errorMessage) : success = false;
}

/// مزوّد المصادقة المحلية الدائمة (يدعم عدة حسابات مشفرة + وضع الضيف السريع).
class AuthProvider extends ChangeNotifier {
  final AppRepository _repository;
  static const _uuid = Uuid();

  List<StoredAccount> _accounts = [];
  UserModel? _currentUser;

  AuthProvider(this._repository) {
    _load();
  }

  UserModel? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isGuest => _currentUser?.isGuest == true;
  bool get hasRegisteredAccount => _accounts.isNotEmpty;

  String get activeUserId => _currentUser?.id ?? 'guest';
  String get userName => _currentUser?.name ?? 'ضيف';
  String get userEmail => _currentUser?.email ?? '';
  String get userRole => _currentUser?.role ?? 'طالب جامعي';

  void _load() {
    _accounts = _repository.loadAccounts();
    _currentUser = _repository.loadActiveUser();
  }

  /// تسجيل الدخول لحساب مسجّل (مقارنة بريد غير حساسة لحالة الأحرف).
  Future<AuthResult> login(String email, String password) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || password.isEmpty) {
      return const AuthResult.error('يرجى إدخال البريد الإلكتروني وكلمة المرور');
    }

    final index = _accounts.indexWhere(
      (a) => a.user.email.toLowerCase() == normalizedEmail,
    );

    if (index == -1) {
      return const AuthResult.error(
        'لا يوجد حساب مسجّل بهذا البريد الإلكتروني. يمكنك إنشاء حساب جديد أو الدخول كضيف.',
      );
    }

    final account = _accounts[index];
    if (!PasswordHasher.verifyPassword(password, account.passwordHash)) {
      return const AuthResult.error('كلمة المرور غير صحيحة');
    }

    _currentUser = account.user;
    await _repository.saveActiveUser(_currentUser);
    notifyListeners();
    return const AuthResult.ok();
  }

  /// إنشاء حساب جديد وتشفير كلمة المرور وتسجيل الدخول مباشرة دون خطوات مكررة.
  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    String role = 'طالب جامعي',
  }) async {
    final trimmedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();

    if (trimmedName.isEmpty || normalizedEmail.isEmpty || password.isEmpty) {
      return const AuthResult.error('يرجى ملء جميع الحقول المطلوبة');
    }

    final exists = _accounts.any(
      (a) => a.user.email.toLowerCase() == normalizedEmail,
    );
    if (exists) {
      return const AuthResult.error('هذا البريد الإلكتروني مسجّل مسبقاً');
    }

    final user = UserModel(
      id: _uuid.v4(),
      name: trimmedName,
      email: normalizedEmail,
      role: role.trim().isEmpty ? 'طالب جامعي' : role.trim(),
      isGuest: false,
    );

    final hash = PasswordHasher.hashPassword(password);
    _accounts = [..._accounts, StoredAccount(user: user, passwordHash: hash)];
    _currentUser = user;

    await _repository.saveAccounts(_accounts);
    await _repository.saveActiveUser(_currentUser);
    notifyListeners();
    return const AuthResult.ok();
  }

  /// الدخول الفوري بدون حساب (Local-First) مع حفظ كامل للبيانات محلياً.
  Future<void> continueAsGuest({String name = 'مستخدم رصيدي'}) async {
    _currentUser = UserModel(
      id: 'guest',
      name: name,
      email: '',
      role: 'طالب جامعي',
      isGuest: true,
    );
    await _repository.saveActiveUser(_currentUser);
    notifyListeners();
  }

  /// تحديث الاسم والدور الشخصي للمستخدم الحالي.
  Future<void> updateProfile({
    required String name,
    required String role,
  }) async {
    final user = _currentUser;
    if (user == null) return;

    final updated = user.copyWith(
      name: name.trim().isEmpty ? user.name : name.trim(),
      role: role.trim().isEmpty ? user.role : role.trim(),
    );
    _currentUser = updated;

    if (!updated.isGuest) {
      _accounts = _accounts.map((acc) {
        if (acc.user.id == updated.id) {
          return StoredAccount(user: updated, passwordHash: acc.passwordHash);
        }
        return acc;
      }).toList();
      await _repository.saveAccounts(_accounts);
    }

    await _repository.saveActiveUser(_currentUser);
    notifyListeners();
  }

  /// تسجيل الخروج (يمسح الجلسة النشطة فقط ويبقي بيانات الحساب معزولة ومحفوظة).
  Future<void> logout() async {
    _currentUser = null;
    await _repository.saveActiveUser(null);
    notifyListeners();
  }
}
