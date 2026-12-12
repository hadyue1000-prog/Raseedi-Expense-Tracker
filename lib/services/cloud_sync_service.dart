import 'package:supabase_flutter/supabase_flutter.dart';
import '../config/supabase_config.dart';
import '../models/category_model.dart';
import '../models/monthly_budget.dart';
import '../models/transaction_model.dart';
import '../models/user_model.dart';

/// نتيجة عملية مصادقة سحابية.
class CloudAuthResult {
  final bool success;
  final UserModel? user;
  final String? errorMessage;
  final bool requiresEmailConfirmation;

  const CloudAuthResult.ok(
    this.user, {
    this.requiresEmailConfirmation = false,
  })  : success = true,
        errorMessage = null;

  const CloudAuthResult.error(this.errorMessage)
      : success = false,
        user = null,
        requiresEmailConfirmation = false;
}

/// لقطة كاملة لبيانات المستخدم للمزامنة ثنائية الاتجاه (Local <-> Cloud).
class CloudSnapshot {
  final List<TransactionModel> transactions;
  final List<CategoryModel> categories;
  final MonthlyBudget? budget;
  final String? currencyCode;

  const CloudSnapshot({
    this.transactions = const [],
    this.categories = const [],
    this.budget,
    this.currencyCode,
  });
}

/// واجهة مجردة لخدمة السحابة تتيح الحقن والاختبار دون اتصال فعلي بالإنترنت.
abstract class CloudSyncService {
  bool get isConfigured;
  UserModel? get currentCloudUser;

  Future<CloudAuthResult> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  });

  Future<CloudAuthResult> signIn({
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<void> updateProfile({
    required String userId,
    required String name,
    required String role,
    String? currencyCode,
  });

  Future<void> upsertTransaction(String userId, TransactionModel tx);
  Future<void> deleteTransaction(String userId, String txId);

  Future<void> upsertCategory(String userId, CategoryModel category);
  Future<void> deleteCategory(String userId, String categoryId);

  Future<void> upsertBudget(String userId, MonthlyBudget budget);

  Future<CloudSnapshot> fetchAllUserData(String userId);
  Future<void> pushAllUserData(String userId, CloudSnapshot snapshot);
}

/// التنفيذ الحقيقي لخدمة السحابة باستخدام Supabase (Auth + PostgreSQL).
class SupabaseCloudSyncService implements CloudSyncService {
  final SupabaseClient? _overrideClient;

  SupabaseCloudSyncService({SupabaseClient? client}) : _overrideClient = client;

  SupabaseClient? get _client => _overrideClient ?? SupabaseConfig.client;

  @override
  bool get isConfigured => _client != null;

  @override
  UserModel? get currentCloudUser {
    final user = _client?.auth.currentUser;
    if (user == null) return null;
    final meta = user.userMetadata ?? const <String, dynamic>{};
    return UserModel(
      id: user.id,
      name: (meta['name'] as String?)?.trim().isNotEmpty == true
          ? (meta['name'] as String).trim()
          : (user.email?.split('@').first ?? 'مستخدم'),
      email: user.email ?? '',
      role: (meta['role'] as String?) ?? 'طالب جامعي',
      isGuest: false,
      isCloudUser: true,
    );
  }

  @override
  Future<CloudAuthResult> signUp({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    final client = _client;
    if (client == null) {
      return const CloudAuthResult.error('لم يتم إعداد اتصال Supabase بعد.');
    }

    try {
      final response = await client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        data: {'name': name.trim(), 'role': role.trim()},
      );

      final supaUser = response.user;
      if (supaUser == null) {
        return const CloudAuthResult.error('تعذّر إنشاء الحساب السحابي.');
      }

      final model = UserModel(
        id: supaUser.id,
        name: name.trim(),
        email: supaUser.email ?? email.trim().toLowerCase(),
        role: role.trim(),
        isGuest: false,
        isCloudUser: true,
      );

      // حفظ الملف الشخصي في جدول profiles (إن وُجدت جلسة فورية)
      if (response.session != null) {
        try {
          await client.from('profiles').upsert({
            'id': model.id,
            'name': model.name,
            'email': model.email,
            'role': model.role,
            'updated_at': DateTime.now().toIso8601String(),
          });
        } catch (_) {
          // قد يتولى الـ Trigger إنشاء الصف بالفعل
        }
      }

      return CloudAuthResult.ok(
        model,
        requiresEmailConfirmation: response.session == null,
      );
    } on AuthException catch (e) {
      return CloudAuthResult.error(_mapAuthError(e.message));
    } catch (e) {
      return CloudAuthResult.error('تعذّر الاتصال بالسحابة: $e');
    }
  }

  @override
  Future<CloudAuthResult> signIn({
    required String email,
    required String password,
  }) async {
    final client = _client;
    if (client == null) {
      return const CloudAuthResult.error('لم يتم إعداد اتصال Supabase بعد.');
    }

    try {
      final response = await client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final supaUser = response.user;
      if (supaUser == null) {
        return const CloudAuthResult.error('بيانات الدخول غير صحيحة.');
      }

      String name =
          (supaUser.userMetadata?['name'] as String?) ??
          supaUser.email?.split('@').first ??
          'مستخدم';
      String role =
          (supaUser.userMetadata?['role'] as String?) ?? 'طالب جامعي';

      try {
        final profile = await client
            .from('profiles')
            .select()
            .eq('id', supaUser.id)
            .maybeSingle();
        if (profile != null) {
          if ((profile['name'] as String?)?.isNotEmpty == true) {
            name = profile['name'] as String;
          }
          if ((profile['role'] as String?)?.isNotEmpty == true) {
            role = profile['role'] as String;
          }
        }
      } catch (_) {}

      return CloudAuthResult.ok(
        UserModel(
          id: supaUser.id,
          name: name,
          email: supaUser.email ?? email.trim().toLowerCase(),
          role: role,
          isGuest: false,
          isCloudUser: true,
        ),
      );
    } on AuthException catch (e) {
      return CloudAuthResult.error(_mapAuthError(e.message));
    } catch (e) {
      return CloudAuthResult.error('تعذّر الاتصال بالسحابة: $e');
    }
  }

  @override
  Future<void> signOut() async {
    final client = _client;
    if (client == null) return;
    try {
      await client.auth.signOut();
    } catch (_) {}
  }

  @override
  Future<void> updateProfile({
    required String userId,
    required String name,
    required String role,
    String? currencyCode,
  }) async {
    final client = _client;
    if (client == null) return;
    await client.from('profiles').upsert({
      'id': userId,
      'name': name,
      'role': role,
      'currency': ?currencyCode,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<void> upsertTransaction(String userId, TransactionModel tx) async {
    final client = _client;
    if (client == null) return;
    await client.from('transactions').upsert(
      {
        'id': tx.id,
        'user_id': userId,
        'title': tx.title,
        'amount': tx.amount,
        'category': tx.category,
        'note': tx.note,
        'type': tx.type.name,
        'date': tx.date.toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      onConflict: 'user_id,id',
    );
  }

  @override
  Future<void> deleteTransaction(String userId, String txId) async {
    final client = _client;
    if (client == null) return;
    await client
        .from('transactions')
        .delete()
        .eq('id', txId)
        .eq('user_id', userId);
  }

  @override
  Future<void> upsertCategory(String userId, CategoryModel category) async {
    final client = _client;
    if (client == null) return;
    await client.from('categories').upsert(
      {
        'id': category.id,
        'user_id': userId,
        'name': category.name,
        'icon_key': category.iconKey,
        'color_value': category.colorValue,
        'description': category.description,
        'type': category.type.name,
        'is_custom': category.isCustom,
        'updated_at': DateTime.now().toIso8601String(),
      },
      onConflict: 'user_id,id',
    );
  }

  @override
  Future<void> deleteCategory(String userId, String categoryId) async {
    final client = _client;
    if (client == null) return;
    await client
        .from('categories')
        .delete()
        .eq('id', categoryId)
        .eq('user_id', userId);
  }

  @override
  Future<void> upsertBudget(String userId, MonthlyBudget budget) async {
    final client = _client;
    if (client == null) return;
    await client.from('budgets').upsert({
      'user_id': userId,
      'overall_limit': budget.overallLimit,
      'category_limits': budget.categoryLimits,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<CloudSnapshot> fetchAllUserData(String userId) async {
    final client = _client;
    if (client == null) return const CloudSnapshot();

    final txRows = await client
        .from('transactions')
        .select()
        .eq('user_id', userId)
        .order('date', ascending: false);

    final transactions = (txRows as List)
        .whereType<Map>()
        .map((r) => TransactionModel.fromJson(Map<String, dynamic>.from(r)))
        .toList();

    final catRows = await client
        .from('categories')
        .select()
        .eq('user_id', userId);

    final categories = (catRows as List).whereType<Map>().map((r) {
      final m = Map<String, dynamic>.from(r);
      return CategoryModel(
        id: m['id']?.toString() ?? '',
        name: m['name']?.toString() ?? '',
        iconKey: m['icon_key']?.toString() ?? 'more_horiz',
        colorValue: (m['color_value'] as num?)?.toInt() ?? 0xFF607D8B,
        description: m['description']?.toString() ?? '',
        type: TransactionType.fromString(m['type']?.toString()),
        isCustom: m['is_custom'] == true,
      );
    }).toList();

    final budgetRow = await client
        .from('budgets')
        .select()
        .eq('user_id', userId)
        .maybeSingle();

    MonthlyBudget? budget;
    if (budgetRow != null) {
      budget = MonthlyBudget.fromJson({
        'overallLimit': budgetRow['overall_limit'],
        'categoryLimits': budgetRow['category_limits'],
      });
    }

    String? currencyCode;
    try {
      final profileRow = await client
          .from('profiles')
          .select('currency')
          .eq('id', userId)
          .maybeSingle();
      currencyCode = profileRow?['currency'] as String?;
    } catch (_) {}

    return CloudSnapshot(
      transactions: transactions,
      categories: categories,
      budget: budget,
      currencyCode: currencyCode,
    );
  }

  @override
  Future<void> pushAllUserData(String userId, CloudSnapshot snapshot) async {
    final client = _client;
    if (client == null) return;

    if (snapshot.transactions.isNotEmpty) {
      final rows = snapshot.transactions
          .map(
            (tx) => {
              'id': tx.id,
              'user_id': userId,
              'title': tx.title,
              'amount': tx.amount,
              'category': tx.category,
              'note': tx.note,
              'type': tx.type.name,
              'date': tx.date.toIso8601String(),
              'updated_at': DateTime.now().toIso8601String(),
            },
          )
          .toList();
      await client.from('transactions').upsert(rows, onConflict: 'user_id,id');
    }

    final customCats = snapshot.categories.where((c) => c.isCustom).toList();
    if (customCats.isNotEmpty) {
      final rows = customCats
          .map(
            (c) => {
              'id': c.id,
              'user_id': userId,
              'name': c.name,
              'icon_key': c.iconKey,
              'color_value': c.colorValue,
              'description': c.description,
              'type': c.type.name,
              'is_custom': c.isCustom,
              'updated_at': DateTime.now().toIso8601String(),
            },
          )
          .toList();
      await client.from('categories').upsert(rows, onConflict: 'user_id,id');
    }

    if (snapshot.budget != null) {
      await upsertBudget(userId, snapshot.budget!);
    }

    if (snapshot.currencyCode != null && snapshot.currencyCode!.isNotEmpty) {
      await client.from('profiles').update({
        'currency': snapshot.currencyCode,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', userId);
    }
  }

  String _mapAuthError(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) {
      return 'البريد الإلكتروني أو كلمة المرور غير صحيحة / Invalid email or password';
    }
    if (lower.contains('user already registered')) {
      return 'هذا البريد الإلكتروني مسجّل مسبقاً / Email is already registered';
    }
    if (lower.contains('email not confirmed')) {
      return 'يرجى تأكيد بريدك الإلكتروني أولاً / Please confirm your email first';
    }
    return raw;
  }
}
