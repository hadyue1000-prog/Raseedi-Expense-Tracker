import 'dart:convert';
import '../../models/category_model.dart';
import '../../models/chat_message.dart';
import '../../models/debt_model.dart';
import '../../models/monthly_budget.dart';
import '../../models/recurring_rule.dart';
import '../../models/transaction_model.dart';
import '../../models/user_model.dart';
import 'local_storage.dart';

/// سجل حساب محلي محفوظ (مع كلمة مرور مجزّأة بـ SHA-256 + Salt).
class StoredAccount {
  final UserModel user;
  final String passwordHash;

  const StoredAccount({
    required this.user,
    required this.passwordHash,
  });

  Map<String, dynamic> toJson() => {
        'user': user.toJson(),
        'passwordHash': passwordHash,
      };

  factory StoredAccount.fromJson(Map<String, dynamic> json) {
    return StoredAccount(
      user: UserModel.fromJson(
        Map<String, dynamic>.from(json['user'] as Map? ?? const {}),
      ),
      passwordHash: json['passwordHash']?.toString() ?? '',
    );
  }
}

class AppRepository {
  final LocalStorage _storage;

  AppRepository(this._storage);

  // ---- مفاتيح الإعدادات العامة ----
  static const _kOnboardingSeen = 'app_onboarding_seen';
  static const _kThemeMode = 'app_theme_mode';
  static const _kCurrencyCode = 'app_currency_code';
  static const _kLanguageCode = 'app_language_code';
  static const _kAccounts = 'app_accounts_v2';
  static const _kActiveUser = 'app_active_user_v2';
  static const _kSupabaseUrl = 'app_supabase_url';
  static const _kSupabaseAnonKey = 'app_supabase_anon_key';
  static const _kLastSyncedAt = 'app_last_synced_at';
  static const _kPinHash = 'app_pin_lock_hash_v1';

  String _txKey(String userId) => 'u_${userId}_transactions_v2';
  String _catKey(String userId) => 'u_${userId}_categories_v2';
  String _budgetKey(String userId) => 'u_${userId}_budget_v2';
  String _chatKey(String userId) => 'u_${userId}_chat_v2';
  String _aiMemKey(String userId) => 'u_${userId}_ai_memory_v1';
  String _debtsKey(String userId) => 'u_${userId}_debts_v1';
  String _recurringKey(String userId) => 'u_${userId}_recurring_v1';
  String _pendingDelKey(String userId, String bucket) =>
      'u_${userId}_pending_del_${bucket}_v1';


  bool getOnboardingSeen() => _storage.getBool(_kOnboardingSeen) ?? false;

  Future<void> setOnboardingSeen(bool seen) =>
      _storage.setBool(_kOnboardingSeen, seen);

  String getThemeModeName() => _storage.getString(_kThemeMode) ?? 'system';

  Future<void> setThemeModeName(String mode) =>
      _storage.setString(_kThemeMode, mode);

  String getCurrencyCode() => _storage.getString(_kCurrencyCode) ?? 'YER';

  Future<void> setCurrencyCode(String code) =>
      _storage.setString(_kCurrencyCode, code);

  String getLanguageCode() => _storage.getString(_kLanguageCode) ?? 'ar';

  Future<void> setLanguageCode(String code) =>
      _storage.setString(_kLanguageCode, code);

  String getSupabaseUrl() => _storage.getString(_kSupabaseUrl) ?? '';

  Future<void> setSupabaseUrl(String url) =>
      _storage.setString(_kSupabaseUrl, url.trim());

  String getSupabaseAnonKey() => _storage.getString(_kSupabaseAnonKey) ?? '';

  Future<void> setSupabaseAnonKey(String key) =>
      _storage.setString(_kSupabaseAnonKey, key.trim());

  DateTime? getLastSyncedAt() {
    final raw = _storage.getString(_kLastSyncedAt);
    return raw != null ? DateTime.tryParse(raw) : null;
  }

  Future<void> setLastSyncedAt(DateTime time) =>
      _storage.setString(_kLastSyncedAt, time.toIso8601String());

  String getPinHash() => _storage.getString(_kPinHash) ?? '';

  bool get hasPinLock => getPinHash().isNotEmpty;

  Future<void> setPinHash(String hash) => _storage.setString(_kPinHash, hash);

  Future<void> clearPinHash() => _storage.remove(_kPinHash);


  List<StoredAccount> loadAccounts() {
    final raw = _storage.getString(_kAccounts);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => StoredAccount.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAccounts(List<StoredAccount> accounts) async {
    final encoded = jsonEncode(accounts.map((a) => a.toJson()).toList());
    await _storage.setString(_kAccounts, encoded);
  }

  UserModel? loadActiveUser() {
    final raw = _storage.getString(_kActiveUser);
    if (raw == null || raw.isEmpty) return null;
    try {
      return UserModel.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> saveActiveUser(UserModel? user) async {
    if (user == null) {
      await _storage.remove(_kActiveUser);
    } else {
      await _storage.setString(_kActiveUser, jsonEncode(user.toJson()));
    }
  }


  List<TransactionModel> loadTransactions(String userId) {
    final raw = _storage.getString(_txKey(userId));
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => TransactionModel.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveTransactions(
    String userId,
    List<TransactionModel> transactions,
  ) async {
    final encoded = jsonEncode(transactions.map((t) => t.toJson()).toList());
    await _storage.setString(_txKey(userId), encoded);
  }

  // ==================== التصنيفات ====================

  List<CategoryModel>? loadCategories(String userId) {
    final raw = _storage.getString(_catKey(userId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => CategoryModel.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCategories(
    String userId,
    List<CategoryModel> categories,
  ) async {
    final encoded = jsonEncode(categories.map((c) => c.toJson()).toList());
    await _storage.setString(_catKey(userId), encoded);
  }

  // ==================== الميزانية ====================

  MonthlyBudget loadBudget(String userId) {
    final raw = _storage.getString(_budgetKey(userId));
    if (raw == null || raw.isEmpty) return const MonthlyBudget();
    try {
      return MonthlyBudget.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return const MonthlyBudget();
    }
  }

  Future<void> saveBudget(String userId, MonthlyBudget budget) async {
    await _storage.setString(_budgetKey(userId), jsonEncode(budget.toJson()));
  }

  // ==================== سجل المحادثة ====================

  List<ChatMessage> loadChatMessages(String userId) {
    final raw = _storage.getString(_chatKey(userId));
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => ChatMessage.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveChatMessages(
    String userId,
    List<ChatMessage> messages,
  ) async {
    // الاحتفاظ بآخر 100 رسالة لتجنب تضخم التخزين
    final trimmed =
        messages.length > 100 ? messages.sublist(messages.length - 100) : messages;
    final encoded = jsonEncode(trimmed.map((m) => m.toJson()).toList());
    await _storage.setString(_chatKey(userId), encoded);
  }

  // ==================== ذاكرة التعلّم الشخصي للمحرك المحلي ====================

  List<dynamic> loadAiPersonalMemory(String userId) {
    final raw = _storage.getString(_aiMemKey(userId));
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      return decoded is List ? decoded : const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveAiPersonalMemory(
    String userId,
    List<Map<String, dynamic>> memory,
  ) async {
    await _storage.setString(_aiMemKey(userId), jsonEncode(memory));
  }

  Future<void> clearAiPersonalMemory(String userId) async {
    await _storage.remove(_aiMemKey(userId));
  }

  // ==================== الديون والسلف ====================

  List<DebtModel> loadDebts(String userId) {
    final raw = _storage.getString(_debtsKey(userId));
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => DebtModel.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveDebts(String userId, List<DebtModel> debts) async {
    final encoded = jsonEncode(debts.map((d) => d.toJson()).toList());
    await _storage.setString(_debtsKey(userId), encoded);
  }

  // ==================== العمليات المتكررة ====================

  List<RecurringRule> loadRecurringRules(String userId) {
    final raw = _storage.getString(_recurringKey(userId));
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list
          .whereType<Map>()
          .map((m) => RecurringRule.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveRecurringRules(
    String userId,
    List<RecurringRule> rules,
  ) async {
    final encoded = jsonEncode(rules.map((r) => r.toJson()).toList());
    await _storage.setString(_recurringKey(userId), encoded);
  }

  // ==================== طابور الحذف الأوفلاين (Sync Tombstones) ====================

  Set<String> loadPendingDeletes(String userId, String bucket) {
    final raw = _storage.getString(_pendingDelKey(userId, bucket));
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => e.toString()).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> savePendingDeletes(
    String userId,
    String bucket,
    Set<String> ids,
  ) async {
    if (ids.isEmpty) {
      await _storage.remove(_pendingDelKey(userId, bucket));
    } else {
      await _storage.setString(
        _pendingDelKey(userId, bucket),
        jsonEncode(ids.toList()),
      );
    }
  }

  Future<void> addPendingDelete(String userId, String bucket, String id) async {
    final ids = loadPendingDeletes(userId, bucket)..add(id);
    await savePendingDeletes(userId, bucket, ids);
  }

  Future<void> removePendingDelete(
    String userId,
    String bucket,
    String id,
  ) async {
    final ids = loadPendingDeletes(userId, bucket);
    if (ids.remove(id)) {
      await savePendingDeletes(userId, bucket, ids);
    }
  }

  /// يتحقق إن كان لدى حساب الضيف بيانات فعلية قابلة للترحيل عند تسجيل حساب جديد.
  bool hasGuestDataToMigrate() {
    return loadTransactions('guest').isNotEmpty ||
        loadDebts('guest').isNotEmpty ||
        loadRecurringRules('guest').isNotEmpty ||
        loadBudget('guest').hasBudget;
  }

  // ==================== النسخ الاحتياطي والاستعادة ====================

  String exportUserBackupJson(String userId) {
    final payload = {
      'version': 3,
      'exportedAt': DateTime.now().toIso8601String(),
      'currency': getCurrencyCode(),
      'transactions':
          loadTransactions(userId).map((t) => t.toJson()).toList(),
      'budget': loadBudget(userId).toJson(),
      'categories':
          (loadCategories(userId) ?? []).map((c) => c.toJson()).toList(),
      'debts': loadDebts(userId).map((d) => d.toJson()).toList(),
      'recurringRules':
          loadRecurringRules(userId).map((r) => r.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<bool> importUserBackupJson(String userId, String jsonString) async {
    try {
      final decoded = jsonDecode(jsonString);
      if (decoded is! Map) return false;
      final map = Map<String, dynamic>.from(decoded);

      if (map['transactions'] is List) {
        final txs = (map['transactions'] as List)
            .whereType<Map>()
            .map((m) => TransactionModel.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        await saveTransactions(userId, txs);
      }

      if (map['budget'] is Map) {
        final budget = MonthlyBudget.fromJson(
          Map<String, dynamic>.from(map['budget'] as Map),
        );
        await saveBudget(userId, budget);
      }

      if (map['categories'] is List && (map['categories'] as List).isNotEmpty) {
        final cats = (map['categories'] as List)
            .whereType<Map>()
            .map((m) => CategoryModel.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        await saveCategories(userId, cats);
      }

      if (map['debts'] is List) {
        final debts = (map['debts'] as List)
            .whereType<Map>()
            .map((m) => DebtModel.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        await saveDebts(userId, debts);
      }

      if (map['recurringRules'] is List) {
        final rules = (map['recurringRules'] as List)
            .whereType<Map>()
            .map((m) => RecurringRule.fromJson(Map<String, dynamic>.from(m)))
            .toList();
        await saveRecurringRules(userId, rules);
      }

      if (map['currency'] is String) {
        await setCurrencyCode(map['currency'] as String);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearUserData(String userId) async {
    await _storage.remove(_txKey(userId));
    await _storage.remove(_catKey(userId));
    await _storage.remove(_budgetKey(userId));
    await _storage.remove(_chatKey(userId));
    await _storage.remove(_aiMemKey(userId));
    await _storage.remove(_debtsKey(userId));
    await _storage.remove(_recurringKey(userId));
    for (final bucket in const ['tx', 'cat', 'debt', 'rec']) {
      await _storage.remove(_pendingDelKey(userId, bucket));
    }
  }
}
