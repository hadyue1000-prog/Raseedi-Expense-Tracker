import 'transaction_model.dart';

/// دورية التكرار التلقائي للعملية المالية.
enum RecurringFrequency {
  daily,
  weekly,
  monthly;

  static RecurringFrequency fromString(String? value) {
    return switch (value) {
      'daily' => RecurringFrequency.daily,
      'weekly' => RecurringFrequency.weekly,
      _ => RecurringFrequency.monthly,
    };
  }
}

/// قاعدة عملية مالية متكررة (إيجار، راتب، باقة إنترنت، مصروف شهري...).
class RecurringRule {
  final String id;
  final String title;
  final double amount;
  final String category;
  final String note;
  final TransactionType type;
  final RecurringFrequency frequency;
  final DateTime nextDueDate;
  final bool isActive;

  const RecurringRule({
    required this.id,
    required this.title,
    required this.amount,
    required this.category,
    this.note = '',
    required this.type,
    required this.frequency,
    required this.nextDueDate,
    this.isActive = true,
  });

  /// يحسب تاريخ الاستحقاق التالي بدقة (مع مراعاة نهاية الأشهر مثل 31 يناير -> 28 فبراير).
  DateTime computeNextOccurrence(DateTime fromDate) {
    switch (frequency) {
      case RecurringFrequency.daily:
        return DateTime(
          fromDate.year,
          fromDate.month,
          fromDate.day + 1,
          fromDate.hour,
          fromDate.minute,
        );
      case RecurringFrequency.weekly:
        return DateTime(
          fromDate.year,
          fromDate.month,
          fromDate.day + 7,
          fromDate.hour,
          fromDate.minute,
        );
      case RecurringFrequency.monthly:
        final nextMonthStart = DateTime(fromDate.year, fromDate.month + 1, 1);
        final lastDayOfNextMonth =
            DateTime(nextMonthStart.year, nextMonthStart.month + 1, 0).day;
        final safeDay =
            fromDate.day > lastDayOfNextMonth ? lastDayOfNextMonth : fromDate.day;
        return DateTime(
          nextMonthStart.year,
          nextMonthStart.month,
          safeDay,
          fromDate.hour,
          fromDate.minute,
        );
    }
  }

  bool isDueBy(DateTime now) {
    if (!isActive) return false;
    final dueDay = DateTime(nextDueDate.year, nextDueDate.month, nextDueDate.day);
    final today = DateTime(now.year, now.month, now.day);
    return !dueDay.isAfter(today);
  }

  RecurringRule copyWith({
    String? id,
    String? title,
    double? amount,
    String? category,
    String? note,
    TransactionType? type,
    RecurringFrequency? frequency,
    DateTime? nextDueDate,
    bool? isActive,
  }) {
    return RecurringRule(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      note: note ?? this.note,
      type: type ?? this.type,
      frequency: frequency ?? this.frequency,
      nextDueDate: nextDueDate ?? this.nextDueDate,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'amount': amount,
      'category': category,
      'note': note,
      'type': type.name,
      'frequency': frequency.name,
      'nextDueDate': nextDueDate.toIso8601String(),
      'isActive': isActive,
    };
  }

  factory RecurringRule.fromJson(Map<String, dynamic> json) {
    return RecurringRule(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
      category: json['category']?.toString() ?? 'أخرى',
      note: json['note']?.toString() ?? '',
      type: TransactionType.fromString(json['type']?.toString()),
      frequency: RecurringFrequency.fromString(json['frequency']?.toString()),
      nextDueDate: DateTime.tryParse(
            (json['nextDueDate'] ?? json['next_due_date'])?.toString() ?? '',
          ) ??
          DateTime.now(),
      isActive: json['isActive'] != false && json['is_active'] != false,
    );
  }
}
