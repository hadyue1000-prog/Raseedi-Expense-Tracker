import 'package:supabase_flutter/supabase_flutter.dart';

/// إعدادات الاتصال بسحابة Supabase.
///
/// الأولوية:
/// 1. القيم المُدخَلة في شاشة الإعدادات (للتجربة السريعة دون إعادة بناء).
/// 2. القيم المُمرَّرة عبر `--dart-define=SUPABASE_URL=...` و`--dart-define=SUPABASE_ANON_KEY=...`.
class SupabaseConfig {
  SupabaseConfig._();

  static const String _envUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _envAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static String _runtimeUrl = '';
  static String _runtimeAnonKey = '';
  static bool _initialized = false;
  static SupabaseClient? _client;

  static String get url =>
      _runtimeUrl.isNotEmpty ? _runtimeUrl : _envUrl.trim();

  static String get anonKey =>
      _runtimeAnonKey.isNotEmpty ? _runtimeAnonKey : _envAnonKey.trim();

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
