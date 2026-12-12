import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../core/utils/currency_formatter.dart';
import '../data/repositories/app_repository.dart';

/// مزوّد الإعدادات العامة للتطبيق (الثيم، العملة، حالة الترحيب، إعدادات الذكاء الاصطناعي).
class ThemeProvider extends ChangeNotifier {
  final AppRepository _repository;

  ThemeMode _themeMode = ThemeMode.system;
  AppCurrency _currency = AppCurrency.yer;
  bool _onboardingSeen = false;

  ThemeProvider(this._repository) {
    _load();
  }

  ThemeMode get themeMode => _themeMode;
  AppCurrency get currency => _currency;
  bool get onboardingSeen => _onboardingSeen;

  bool get isDarkMode => _themeMode == ThemeMode.dark;

  String get runtimeApiKey => _repository.getRuntimeApiKey();
  String get runtimeProxyUrl => _repository.getRuntimeProxyUrl();

  void _load() {
    _onboardingSeen = _repository.getOnboardingSeen();
    _currency = AppCurrency.fromCode(_repository.getCurrencyCode());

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
  }

  void reload() {
    _load();
    notifyListeners();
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
}
