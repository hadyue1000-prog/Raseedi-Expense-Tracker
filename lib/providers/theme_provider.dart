import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../config/supabase_config.dart';
import '../core/utils/currency_formatter.dart';
import '../data/repositories/app_repository.dart';

/// مزوّد الإعدادات العامة (الثيم، اللغة، العملة، حالة المزامنة، إعدادات AI وSupabase).
class ThemeProvider extends ChangeNotifier {
  final AppRepository _repository;

  ThemeMode _themeMode = ThemeMode.system;
  AppCurrency _currency = AppCurrency.yer;
  Locale _locale = const Locale('ar');
  bool _onboardingSeen = false;

  bool _isSyncing = false;
  DateTime? _lastSyncedAt;
  String? _lastSyncError;

  ThemeProvider(this._repository) {
    _load();
  }

  ThemeMode get themeMode => _themeMode;
  AppCurrency get currency => _currency;
  Locale get locale => _locale;
  bool get isArabic => _locale.languageCode == 'ar';
  bool get onboardingSeen => _onboardingSeen;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  bool get isSyncing => _isSyncing;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  String? get lastSyncError => _lastSyncError;

  String get runtimeApiKey => _repository.getRuntimeApiKey();
  String get runtimeProxyUrl => _repository.getRuntimeProxyUrl();
  String get runtimeSupabaseUrl => _repository.getSupabaseUrl();
  String get runtimeSupabaseAnonKey => _repository.getSupabaseAnonKey();

  void _load() {
    _onboardingSeen = _repository.getOnboardingSeen();
    _currency = AppCurrency.fromCode(_repository.getCurrencyCode());
    final langCode = _repository.getLanguageCode();
    _locale = Locale(langCode == 'en' ? 'en' : 'ar');
    _lastSyncedAt = _repository.getLastSyncedAt();

    final modeName = _repository.getThemeModeName();
    _themeMode = switch (modeName) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.system,
    };

    ApiConfig.setRuntimeCredentials(
      apiKey: _repository.getRuntimeApiKey(),
      proxyUrl: _repository.getRuntimeProxyUrl(),
    );

    SupabaseConfig.setRuntimeCredentials(
      url: _repository.getSupabaseUrl(),
      anonKey: _repository.getSupabaseAnonKey(),
    );
  }

  void reload() {
    _load();
    notifyListeners();
  }

  Future<void> setLanguageCode(String code) async {
    final normalized = code == 'en' ? 'en' : 'ar';
    if (_locale.languageCode == normalized) return;
    _locale = Locale(normalized);
    notifyListeners();
    await _repository.setLanguageCode(normalized);
  }

  Future<void> toggleLanguage() async {
    await setLanguageCode(isArabic ? 'en' : 'ar');
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    final name = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
    };
    notifyListeners();
    await _repository.setThemeModeName(name);
  }

  Future<void> toggleTheme() async {
    await setThemeMode(isDarkMode ? ThemeMode.light : ThemeMode.dark);
  }

  Future<void> setCurrency(AppCurrency currency) async {
    if (_currency == currency) return;
    _currency = currency;
    notifyListeners();
    await _repository.setCurrencyCode(currency.code);
  }

  Future<void> markOnboardingSeen() async {
    if (_onboardingSeen) return;
    _onboardingSeen = true;
    notifyListeners();
    await _repository.setOnboardingSeen(true);
  }

  Future<void> saveAiSettings({
    required String apiKey,
    required String proxyUrl,
  }) async {
    await _repository.setRuntimeApiKey(apiKey);
    await _repository.setRuntimeProxyUrl(proxyUrl);
    ApiConfig.setRuntimeCredentials(apiKey: apiKey, proxyUrl: proxyUrl);
    notifyListeners();
  }

  Future<bool> saveSupabaseSettings({
    required String url,
    required String anonKey,
  }) async {
    await _repository.setSupabaseUrl(url);
    await _repository.setSupabaseAnonKey(anonKey);
    SupabaseConfig.setRuntimeCredentials(url: url, anonKey: anonKey);
    final initialized = await SupabaseConfig.initializeIfConfigured();
    notifyListeners();
    return initialized;
  }

  void setSyncStatus({
    required bool syncing,
    DateTime? syncedAt,
    String? error,
  }) {
    _isSyncing = syncing;
    if (syncedAt != null) {
      _lastSyncedAt = syncedAt;
      _repository.setLastSyncedAt(syncedAt);
    }
    _lastSyncError = error;
    notifyListeners();
  }
}
