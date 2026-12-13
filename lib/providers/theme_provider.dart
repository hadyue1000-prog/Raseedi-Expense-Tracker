import 'package:flutter/material.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/password_hasher.dart';
import '../data/repositories/app_repository.dart';

/// مزوّد الإعدادات العامة (الثيم، اللغة، العملة، قفل PIN، وحالة المزامنة).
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

  bool get hasPinLock => _repository.hasPinLock;

  Future<void> setPinLock(String pin) async {
    final hash = PasswordHasher.hashPassword(pin.trim());
    await _repository.setPinHash(hash);
    notifyListeners();
  }

  bool verifyPin(String pin) {
    final stored = _repository.getPinHash();
    if (stored.isEmpty) return true;
    return PasswordHasher.verifyPassword(pin.trim(), stored);
  }

  Future<void> clearPinLock() async {
    await _repository.clearPinHash();
    notifyListeners();
  }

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
