import 'package:flutter/material.dart';
import '../data/repositories/app_repository.dart';
import '../models/monthly_budget.dart';
import '../services/cloud_sync_service.dart';

/// مزوّد الميزانية الشهرية (الحد الكلي + حدود فرعية لكل تصنيف) مع مزامنة سحابية ومحلية.
class BudgetProvider extends ChangeNotifier {
  final AppRepository _repository;
  final CloudSyncService _cloud;

  String _userId = 'guest';
  bool _cloudSyncEnabled = false;
  MonthlyBudget _budget = const MonthlyBudget();

  BudgetProvider(
    this._repository, {
    CloudSyncService? cloudSyncService,
  }) : _cloud = cloudSyncService ?? SupabaseCloudSyncService();

  MonthlyBudget get budget => _budget;
  double get monthlyBudget => _budget.overallLimit;
  bool get hasBudget => _budget.hasBudget;
  Map<String, double> get categoryLimits =>
      Map.unmodifiable(_budget.categoryLimits);

  void loadForUser(String userId, {bool cloudSyncEnabled = false}) {
    _userId = userId;
    _cloudSyncEnabled = cloudSyncEnabled;
    _budget = _repository.loadBudget(userId);
    notifyListeners();
  }

  Future<MonthlyBudget> mergeCloudBudget(MonthlyBudget? cloudBudget) async {
    if (cloudBudget != null &&
        (cloudBudget.overallLimit > 0 ||
            cloudBudget.categoryLimits.isNotEmpty)) {
      final mergedCats = Map<String, double>.from(_budget.categoryLimits)
        ..addAll(cloudBudget.categoryLimits);
      _budget = MonthlyBudget(
        overallLimit: cloudBudget.overallLimit > 0
            ? cloudBudget.overallLimit
            : _budget.overallLimit,
        categoryLimits: mergedCats,
      );
      notifyListeners();
      await _repository.saveBudget(_userId, _budget);
    }
    return _budget;
  }

  void reset() {
    _userId = 'guest';
    _cloudSyncEnabled = false;
    _budget = const MonthlyBudget();
    notifyListeners();
  }

  double usageRatio(double monthlySpent) => _budget.usageRatio(monthlySpent);

  double usagePercent(double monthlySpent) =>
      _budget.usagePercent(monthlySpent);

  bool isNearLimit(double monthlySpent) {
    if (!hasBudget) return false;
    final ratio = monthlySpent / monthlyBudget;
    return ratio >= 0.8 && ratio < 1.0;
  }

  bool isExceeded(double monthlySpent) {
    if (!hasBudget) return false;
    return monthlySpent >= monthlyBudget;
  }

  Future<void> updateBudget(double newBudget) async {
    if (newBudget < 0 || newBudget.isNaN || newBudget.isInfinite) return;
    _budget = _budget.copyWith(
      overallLimit: double.parse(newBudget.toStringAsFixed(2)),
    );
    notifyListeners();
    await _repository.saveBudget(_userId, _budget);
    await _syncBudget();
  }

  Future<void> setCategoryBudget(String categoryName, double limit) async {
    if (limit.isNaN || limit.isInfinite) return;
    final next = Map<String, double>.from(_budget.categoryLimits);
    if (limit <= 0) {
      next.remove(categoryName);
    } else {
      next[categoryName] = double.parse(limit.toStringAsFixed(2));
    }
    _budget = _budget.copyWith(categoryLimits: next);
    notifyListeners();
    await _repository.saveBudget(_userId, _budget);
    await _syncBudget();
  }

  Future<void> removeCategoryBudget(String categoryName) async {
    if (!_budget.categoryLimits.containsKey(categoryName)) return;
    final next = Map<String, double>.from(_budget.categoryLimits)
      ..remove(categoryName);
    _budget = _budget.copyWith(categoryLimits: next);
    notifyListeners();
    await _repository.saveBudget(_userId, _budget);
    await _syncBudget();
  }

  Future<void> _syncBudget() async {
    if (_cloudSyncEnabled && _cloud.isConfigured) {
      try {
        await _cloud.upsertBudget(_userId, _budget);
      } catch (_) {}
    }
  }
}
