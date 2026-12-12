import 'package:supabase_flutter/supabase_flutter.dart';

/// إعدادات الاتصال بسحابة Supabase.
///
/// الأولوية:
/// 1. القيم المُدخَلة في شاشة الإعدادات (للتجربة أو التخصيص دون إعادة بناء).
/// 2. القيم المُمرَّرة عبر `--dart-define=SUPABASE_URL=...`
///    و`--dart-define=SUPABASE_PUBLISHABLE_KEY=...` (أو `SUPABASE_ANON_KEY`).
/// 3. إعدادات مشروع رصيدي السحابي الافتراضية (المفتاح العام Publishable محمي بـ RLS).
class SupabaseConfig {
  SupabaseConfig._();

  static const String defaultProjectUrl =
      'https://yhzchnaaktpfidjqxnhm.supabase.co';
  static const String defaultPublishableKey =
      'sb_publishable_id1d_MO4tOLr_H71RbgiEw_fnR6iDZt';

  static const String _envUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: defaultProjectUrl,
  );
  static const String _envPublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const String _envAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: defaultPublishableKey,
  );

  static String _runtimeUrl = '';
  static String _runtimeAnonKey = '';
  static bool _initialized = false;
  static SupabaseClient? _client;

  static String get url =>
      _runtimeUrl.isNotEmpty ? _runtimeUrl : _envUrl.trim();

  static String get anonKey {
    if (_runtimeAnonKey.isNotEmpty) return _runtimeAnonKey;
    if (_envPublishableKey.trim().isNotEmpty) return _envPublishableKey.trim();
    return _envAnonKey.trim();
  }

  static bool get isConfigured {
    final u = url;
    final k = anonKey;
    return u.startsWith('https://') && k.length > 20;
  }

  static SupabaseClient? get client => _client;

  static void setRuntimeCredentials({
    required String url,
    required String anonKey,
  }) {
    _runtimeUrl = url.trim();
    _runtimeAnonKey = anonKey.trim();
  }

  /// تهيئة Supabase بأمان عند وجود بيانات اتصال صالحة دون إسقاط التطبيق إن غابت.
  static Future<bool> initializeIfConfigured() async {
    if (!isConfigured) {
      _client = null;
      return false;
    }

    try {
      if (!_initialized) {
        await Supabase.initialize(
          url: url,
          publishableKey: anonKey,
        );
        _initialized = true;
        _client = Supabase.instance.client;
      } else {
        // عند تغيير الرابط أثناء تشغيل التطبيق ننشئ عميلاً محدثاً مباشرة
        _client = SupabaseClient(url, anonKey);
      }
      return true;
    } catch (_) {
      _client = null;
      return false;
    }
  }

  static void resetForTesting() {
    _runtimeUrl = '';
    _runtimeAnonKey = '';
    _client = null;
  }
}
