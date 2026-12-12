/// إعدادات الاتصال بخدمة الذكاء الاصطناعي (Gemini).
///
/// الأولوية:
/// 1. رابط خادم وسيط (Backend Proxy) مُمرَّر عبر `--dart-define=GEMINI_PROXY_URL=...` أو من الإعدادات.
/// 2. مفتاح Gemini مُمرَّر عبر `--dart-define=GEMINI_API_KEY=...` (للتطوير المحلي).
/// 3. مفتاح محلي اختياري يُدخله المطور في شاشة الإعدادات (لا يُضمَّن أبداً في حزمة التطبيق).
class ApiConfig {
  ApiConfig._();

  static const String _envProxyUrl = String.fromEnvironment('GEMINI_PROXY_URL');
  static const String _envApiKey = String.fromEnvironment('GEMINI_API_KEY');

  static const String modelName = 'gemini-2.5-flash';

  static const String _defaultBaseHost =
      'https://generativelanguage.googleapis.com/v1beta/models';

  static String _runtimeProxyUrl = '';
  static String _runtimeApiKey = '';

  static void setRuntimeCredentials({String? apiKey, String? proxyUrl}) {
    if (apiKey != null) _runtimeApiKey = apiKey.trim();
    if (proxyUrl != null) _runtimeProxyUrl = proxyUrl.trim();
  }

  static void clearRuntimeCredentials() {
    _runtimeApiKey = '';
    _runtimeProxyUrl = '';
  }

  static String get proxyUrl {
    if (_runtimeProxyUrl.isNotEmpty) return _runtimeProxyUrl;
    return _envProxyUrl.trim();
  }

  static String get geminiApiKey {
    if (_runtimeApiKey.isNotEmpty) return _runtimeApiKey;
    return _envApiKey.trim();
  }

  static bool get useProxy => proxyUrl.isNotEmpty;

  static bool get isApiKeySet =>
      geminiApiKey.isNotEmpty &&
      geminiApiKey != 'PUT_YOUR_GEMINI_API_KEY_HERE';

  static bool get isConfigured => useProxy || isApiKeySet;

  static Uri buildGenerateUri() {
    if (useProxy) {
      final base = proxyUrl.endsWith('/')
          ? proxyUrl.substring(0, proxyUrl.length - 1)
          : proxyUrl;
      return Uri.parse('$base/generate');
    }
    return Uri.parse(
      '$_defaultBaseHost/$modelName:generateContent?key=$geminiApiKey',
    );
  }

  static Uri buildStreamUri() {
    if (useProxy) {
      final base = proxyUrl.endsWith('/')
          ? proxyUrl.substring(0, proxyUrl.length - 1)
          : proxyUrl;
      return Uri.parse('$base/stream');
    }
    return Uri.parse(
      '$_defaultBaseHost/$modelName:streamGenerateContent?alt=sse&key=$geminiApiKey',
    );
  }
}
