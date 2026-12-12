enum TransactionType {
  income,
  expense;

  static TransactionType fromString(String? value) {
    return value == 'income' ? TransactionType.income : TransactionType.expense;
  }
}

/// نموذج العملية المالية (دخل أو مصروف).
class TransactionModel {
  final String id;
  final String title;
  final double amount;
  final String category;
  final String note;
  final TransactionType type;
  final DateTime date;

  const TransactionModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.category,
    required this.note,
    required this.type,
    required this.date,
  });

  TransactionModel copyWith({
    String? id,
    String? title,
    double? amount,
    String? category,
    String? note,
    TransactionType? type,
    DateTime? date,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      title: title ?? this.title,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      note: note ?? this.note,
      type: type ?? this.type,
      date: date ?? this.date,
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
      'date': date.toIso8601String(),
    };
  }

  factory TransactionModel.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['amount'];
    final double parsedAmount = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse(rawAmount?.toString() ?? '') ?? 0.0;

    return TransactionModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      amount: parsedAmount,
      category: json['category']?.toString() ?? 'أخرى',
      note: json['note']?.toString() ?? '',
      type: TransactionType.fromString(json['type']?.toString()),
      date: DateTime.tryParse(json['date']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TransactionModel &&
        other.id == id &&
        other.title == title &&
        other.amount == amount &&
        other.category == category &&
        other.note == note &&
        other.type == type &&
        other.date == date;
  }

  @override
  int get hashCode =>
      Object.hash(id, title, amount, category, note, type, date);
}
