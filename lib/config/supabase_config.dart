import 'package:supabase_flutter/supabase_flutter.dart';

/// إعدادات الاتصال المدمجة بسحابة Supabase.
///
/// مدمجة مباشرة في الكود (المفتاح العام Publishable محمي بالكامل بسياسات RLS على الخادم)،
/// مع إمكانية تجاوزها للمطورين عبر `--dart-define=SUPABASE_URL=...`
/// و`--dart-define=SUPABASE_PUBLISHABLE_KEY=...`.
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

  static bool _initialized = false;
  static SupabaseClient? _client;

  static String get url => _envUrl.trim();

  static String get publishableKey =>
      _envPublishableKey.trim().isNotEmpty
          ? _envPublishableKey.trim()
          : _envAnonKey.trim();

  static bool get isConfigured =>
      url.startsWith('https://') && publishableKey.length > 20;

  static SupabaseClient? get client => _client;

  /// تهيئة Supabase بأمان عند تشغيل التطبيق دون إسقاطه عند انقطاع الشبكة.
  static Future<bool> initializeIfConfigured() async {
    if (!isConfigured) {
      _client = null;
      return false;
    }

    try {
      if (!_initialized) {
        await Supabase.initialize(
          url: url,
          publishableKey: publishableKey,
        );
        _initialized = true;
      }
      _client = Supabase.instance.client;
      return true;
    } catch (_) {
      _client = null;
      return false;
    }
  }

  static void resetForTesting() {
    _client = null;
  }
}
