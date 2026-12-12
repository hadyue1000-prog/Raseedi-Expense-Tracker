/// نموذج الميزانية الشهرية (الحد العام + حدود اختيارية لكل تصنيف).
class MonthlyBudget {
  final double overallLimit;
  final Map<String, double> categoryLimits;

  const MonthlyBudget({
    this.overallLimit = 0,
    this.categoryLimits = const {},
  });

  bool get hasBudget => overallLimit > 0;

  /// حساب آمن لنسبة الاستهلاك (0.0 إلى 1.0) — لا يُنتج NaN أو Infinity أبداً.
  double usageRatio(double spent) {
    if (overallLimit <= 0 || spent <= 0) return 0.0;
    return (spent / overallLimit).clamp(0.0, 1.0);
  }

  /// النسبة المئوية الحقيقية (قد تتجاوز 100% عند تجاوز الميزانية).
  double usagePercent(double spent) {
    if (overallLimit <= 0 || spent <= 0) return 0.0;
    return (spent / overallLimit) * 100.0;
  }

  double categoryUsageRatio(String categoryName, double spent) {
    final limit = categoryLimits[categoryName] ?? 0;
    if (limit <= 0 || spent <= 0) return 0.0;
    return (spent / limit).clamp(0.0, 1.0);
  }

  MonthlyBudget copyWith({
    double? overallLimit,
    Map<String, double>? categoryLimits,
  }) {
    return MonthlyBudget(
      overallLimit: overallLimit ?? this.overallLimit,
      categoryLimits: categoryLimits ?? this.categoryLimits,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'overallLimit': overallLimit,
      'categoryLimits': categoryLimits,
    };
  }

  factory MonthlyBudget.fromJson(Map<String, dynamic> json) {
    final rawLimit = json['overallLimit'];
    final overall = rawLimit is num ? rawLimit.toDouble() : 0.0;

    final rawCat = json['categoryLimits'];
    final catMap = <String, double>{};
    if (rawCat is Map) {
      rawCat.forEach((key, value) {
        if (value is num && value > 0) {
          catMap[key.toString()] = value.toDouble();
        }
      });
    }

    return MonthlyBudget(
      overallLimit: overall >= 0 ? overall : 0.0,
      categoryLimits: catMap,
    );
  }
}
