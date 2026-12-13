import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../core/utils/password_hasher.dart';
import '../data/repositories/app_repository.dart';
import '../models/user_model.dart';
import '../services/cloud_sync_service.dart';

class AuthResult {
  final bool success;
  final String? errorMessage;
  final bool requiresEmailConfirmation;

  const AuthResult.ok({this.requiresEmailConfirmation = false})
      : success = true,
        errorMessage = null;

  const AuthResult.error(this.errorMessage)
      : success = false,
        requiresEmailConfirmation = false;
}

/// مزوّد المصادقة الهجين: يدعم Supabase Auth السحابي عند ضبطه، مع وضع محلي دائم ووضع ضيف.
class AuthProvider extends ChangeNotifier {
  final AppRepository _repository;
  final CloudSyncService _cloud;
  static const _uuid = Uuid();

  List<StoredAccount> _accounts = [];
  UserModel? _currentUser;

  AuthProvider(
    this._repository, {
    CloudSyncService? cloudSyncService,
  }) : _cloud = cloudSyncService ?? SupabaseCloudSyncService() {
    _load();
  }

  UserModel? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get isGuest => _currentUser?.isGuest == true;
  bool get isCloudUser => _currentUser?.isCloudUser == true;
  bool get isCloudConfigured => _cloud.isConfigured;
  bool get hasRegisteredAccount => _accounts.isNotEmpty;

  String get activeUserId => _currentUser?.id ?? 'guest';
  String get userName => _currentUser?.name ?? 'مستخدم';
  String get userEmail => _currentUser?.email ?? '';
  String get userRole => _currentUser?.role ?? 'طالب جامعي';

  void _load() {
    _accounts = _repository.loadAccounts();
    _currentUser = _repository.loadActiveUser();

    // استعادة جلسة Supabase النشطة تلقائياً إن وُجدت
    final cloudUser = _cloud.currentCloudUser;
    if (cloudUser != null) {
      _currentUser = cloudUser;
    }
  }

  /// تسجيل الدخول (عبر Supabase السحابي إن كان مفعّلاً، أو محلياً كبديل فوري).
  Future<AuthResult> login(
    String email,
    String password, {
    bool isArabic = true,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || password.isEmpty) {
      return AuthResult.error(
        isArabic
            ? 'يرجى إدخال البريد الإلكتروني وكلمة المرور'
            : 'Please enter email and password',
      );
    }

    if (_cloud.isConfigured) {
      final cloudRes = await _cloud.signIn(
        email: normalizedEmail,
        password: password,
      );
      if (cloudRes.success && cloudRes.user != null) {
        _currentUser = cloudRes.user;
        notifyListeners();
        await _repository.saveActiveUser(_currentUser);
        return const AuthResult.ok();
      }
      return AuthResult.error(
        cloudRes.errorMessage ??
            (isArabic ? 'تعذّر تسجيل الدخول السحابي' : 'Cloud sign-in failed'),
      );
    }

    final index = _accounts.indexWhere(
      (a) => a.user.email.toLowerCase() == normalizedEmail,
    );

    if (index == -1) {
      return AuthResult.error(
        isArabic
            ? 'لا يوجد حساب مسجّل بهذا البريد الإلكتروني. يمكنك إنشاء حساب جديد أو الدخول كضيف.'
            : 'No account found with this email. Create an account or continue as guest.',
      );
    }

    final account = _accounts[index];
    if (!PasswordHasher.verifyPassword(password, account.passwordHash)) {
      return AuthResult.error(
        isArabic ? 'كلمة المرور غير صحيحة' : 'Incorrect password',
      );
    }

    _currentUser = account.user;
    notifyListeners();
    await _repository.saveActiveUser(_currentUser);
    return const AuthResult.ok();
  }

  /// إنشاء حساب جديد (سحابياً عبر Supabase إن كان مفعّلاً، أو محلياً مع تشفير SHA-256).
  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    String role = 'طالب جامعي',
    bool isArabic = true,
  }) async {
    final trimmedName = name.trim();
    final normalizedEmail = email.trim().toLowerCase();

    if (trimmedName.isEmpty || normalizedEmail.isEmpty || password.isEmpty) {
      return AuthResult.error(
        isArabic
            ? 'يرجى ملء جميع الحقول المطلوبة'
            : 'Please fill all required fields',
      );
    }

    if (_cloud.isConfigured) {
      final cloudRes = await _cloud.signUp(
        name: trimmedName,
        email: normalizedEmail,
        password: password,
        role: role.trim().isEmpty ? 'طالب جامعي' : role.trim(),
      );
      if (!cloudRes.success) {
        return AuthResult.error(
          cloudRes.errorMessage ??
              (isArabic ? 'تعذّر إنشاء الحساب السحابي' : 'Cloud sign-up failed'),
        );
      }
      if (cloudRes.requiresEmailConfirmation) {
        return const AuthResult.ok(requiresEmailConfirmation: true);
      }
      _currentUser = cloudRes.user;
      notifyListeners();
      await _repository.saveActiveUser(_currentUser);
      return const AuthResult.ok();
    }

    final exists = _accounts.any(
      (a) => a.user.email.toLowerCase() == normalizedEmail,
    );
    if (exists) {
      return AuthResult.error(
        isArabic
            ? 'هذا البريد الإلكتروني مسجّل مسبقاً'
            : 'This email is already registered',
      );
    }

    final user = UserModel(
      id: _uuid.v4(),
      name: trimmedName,
      email: normalizedEmail,
      role: role.trim().isEmpty ? 'طالب جامعي' : role.trim(),
      isGuest: false,
      isCloudUser: false,
    );

    final hash = PasswordHasher.hashPassword(password);
    _accounts = [..._accounts, StoredAccount(user: user, passwordHash: hash)];
    _currentUser = user;

    notifyListeners();
    await _repository.saveAccounts(_accounts);
    await _repository.saveActiveUser(_currentUser);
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
      isCloudUser: false,
    );
    notifyListeners();
    await _repository.saveActiveUser(_currentUser);
  }

  /// تحديث الاسم والدور الشخصي محلياً وسحابياً.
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
    notifyListeners();

    if (!updated.isGuest && !updated.isCloudUser) {
      _accounts = _accounts.map((acc) {
        if (acc.user.id == updated.id) {
          return StoredAccount(user: updated, passwordHash: acc.passwordHash);
        }
        return acc;
      }).toList();
      await _repository.saveAccounts(_accounts);
    }

    await _repository.saveActiveUser(_currentUser);

    if (updated.isCloudUser && _cloud.isConfigured) {
      try {
        await _cloud.updateProfile(
          userId: updated.id,
          name: updated.name,
          role: updated.role,
        );
      } catch (_) {}
    }
  }

  /// إرسال رابط استعادة كلمة المرور عبر Supabase Auth.
  Future<AuthResult> sendPasswordResetEmail(
    String email, {
    bool isArabic = true,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty || !normalized.contains('@')) {
      return AuthResult.error(
        isArabic
            ? 'يرجى إدخال بريد إلكتروني صحيح'
            : 'Please enter a valid email address',
      );
    }
    if (!_cloud.isConfigured) {
      return AuthResult.error(
        isArabic
            ? 'استعادة كلمة المرور تتطلب اتصال Supabase السحابي'
            : 'Password reset requires Supabase cloud connection',
      );
    }
    final res = await _cloud.sendPasswordResetEmail(normalized);
    if (res.success) return const AuthResult.ok();
    return AuthResult.error(
      res.errorMessage ??
          (isArabic
              ? 'تعذّر إرسال رابط استعادة كلمة المرور'
              : 'Failed to send password reset email'),
    );
  }

  bool get hasGuestDataToMigrate =>
      _currentUser != null &&
      !isGuest &&
      _repository.hasGuestDataToMigrate();

  /// يرحّل بيانات وضع الضيف (العمليات، الميزانية، التصنيفات المخصصة، الديون، العمليات المتكررة)
  /// إلى الحساب النشط الحالي ثم يفرّغ بيانات الضيف.
  Future<int> migrateGuestDataToCurrentUser() async {
    final targetId = _currentUser?.id;
    if (targetId == null || targetId == 'guest') return 0;

    int movedCount = 0;

    // 1. العمليات المالية
    final guestTxs = _repository.loadTransactions('guest');
    if (guestTxs.isNotEmpty) {
      final existing = _repository.loadTransactions(targetId);
      final map = {for (final t in existing) t.id: t};
      for (final t in guestTxs) {
        map[t.id] = t;
      }
      await _repository.saveTransactions(targetId, map.values.toList());
      movedCount += guestTxs.length;
    }

    // 2. التصنيفات المخصصة
    final guestCats = _repository.loadCategories('guest') ?? const [];
    final customGuestCats = guestCats.where((c) => c.isCustom).toList();
    if (customGuestCats.isNotEmpty) {
      final existingCats = _repository.loadCategories(targetId) ?? [];
      final catMap = {for (final c in existingCats) c.id: c};
      for (final c in customGuestCats) {
        catMap[c.id] = c;
      }
      await _repository.saveCategories(targetId, catMap.values.toList());
    }

    // 3. الميزانية
    final guestBudget = _repository.loadBudget('guest');
    final targetBudget = _repository.loadBudget(targetId);
    if (guestBudget.hasBudget && !targetBudget.hasBudget) {
      await _repository.saveBudget(targetId, guestBudget);
    }

    // 4. الديون والسلف
    final guestDebts = _repository.loadDebts('guest');
    if (guestDebts.isNotEmpty) {
      final existingDebts = _repository.loadDebts(targetId);
      final dMap = {for (final d in existingDebts) d.id: d};
      for (final d in guestDebts) {
        dMap[d.id] = d;
      }
      await _repository.saveDebts(targetId, dMap.values.toList());
      movedCount += guestDebts.length;
    }

    // 5. العمليات المتكررة
    final guestRecs = _repository.loadRecurringRules('guest');
    if (guestRecs.isNotEmpty) {
      final existingRecs = _repository.loadRecurringRules(targetId);
      final rMap = {for (final r in existingRecs) r.id: r};
      for (final r in guestRecs) {
        rMap[r.id] = r;
      }
      await _repository.saveRecurringRules(targetId, rMap.values.toList());
      movedCount += guestRecs.length;
    }

    await _repository.clearUserData('guest');
    notifyListeners();
    return movedCount;
  }

  /// تسجيل الخروج (سحابياً ومحلياً مع الإبقاء على بيانات المستخدم معزولة ومحفوظة).
  Future<void> logout() async {
    final wasCloud = _currentUser?.isCloudUser == true;
    _currentUser = null;
    notifyListeners();
    await _repository.saveActiveUser(null);
    if (wasCloud && _cloud.isConfigured) {
      await _cloud.signOut();
    }
  }
}
