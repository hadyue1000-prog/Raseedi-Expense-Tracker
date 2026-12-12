import 'package:flutter/material.dart';
import '../data/repositories/app_repository.dart';
import '../models/monthly_budget.dart';

/// مزوّد الميزانية الشهرية (الحد الكلي + حدود فرعية لكل تصنيف) مع حماية تامة ضد القسمة على صفر.
class BudgetProvider extends ChangeNotifier {
  final AppRepository _repository;

  String _userId = 'guest';
  MonthlyBudget _budget = const MonthlyBudget();

  BudgetProvider(this._repository);

  MonthlyBudget get budget => _budget;
  double get monthlyBudget => _budget.overallLimit;
  bool get hasBudget => _budget.hasBudget;
  Map<String, double> get categoryLimits =>
      Map.unmodifiable(_budget.categoryLimits);

  void loadForUser(String userId) {
    _userId = userId;
    _budget = _repository.loadBudget(userId);
    notifyListeners();
  }

  void reset() {
    _userId = 'guest';
    _budget = const MonthlyBudget();
    notifyListeners();
  }

  /// نسبة الاستهلاك الآمنة بين 0.0 و 1.0 (لا ترجع NaN أبداً).
  double usageRatio(double monthlySpent) => _budget.usageRatio(monthlySpent);

  /// النسبة المئوية الفعلية (مثلاً 115.0 عند التجاوز).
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
  }

  Future<void> removeCategoryBudget(String categoryName) async {
    if (!_budget.categoryLimits.containsKey(categoryName)) return;
    final next = Map<String, double>.from(_budget.categoryLimits)
      ..remove(categoryName);
    _budget = _budget.copyWith(categoryLimits: next);
    notifyListeners();
    await _repository.saveBudget(_userId, _budget);
  }
}
