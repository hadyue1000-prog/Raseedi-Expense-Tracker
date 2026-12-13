/// اتجاه الدين: مستحق لي (أسلفت غيري) أو مستحق عليّ (استلفت من غيري).
enum DebtDirection {
  owedToMe,
  owedByMe;

  static DebtDirection fromString(String? value) {
    return value == 'owedToMe' ? DebtDirection.owedToMe : DebtDirection.owedByMe;
  }
}

/// نموذج دين أو سلفة مع دعم السداد الجزئي والكلي وموعد الاستحقاق.
class DebtModel {
  final String id;
  final String personName;
  final double totalAmount;
  final double paidAmount;
  final DebtDirection direction;
  final String note;
  final DateTime createdAt;
  final DateTime? dueDate;
  final bool isSettled;

  const DebtModel({
    required this.id,
    required this.personName,
    required this.totalAmount,
    this.paidAmount = 0,
    required this.direction,
    this.note = '',
    required this.createdAt,
    this.dueDate,
    this.isSettled = false,
  });

  double get remainingAmount {
    if (isSettled) return 0;
    final rem = totalAmount - paidAmount;
    return rem <= 0 ? 0 : double.parse(rem.toStringAsFixed(2));
  }

  double get progressRatio {
    if (totalAmount <= 0) return 0;
    if (isSettled) return 1.0;
    return (paidAmount / totalAmount).clamp(0.0, 1.0);
  }

  bool get isOverdue =>
      !isSettled &&
      dueDate != null &&
      DateTime.now().isAfter(
        DateTime(dueDate!.year, dueDate!.month, dueDate!.day, 23, 59, 59),
      );

  DebtModel copyWith({
    String? id,
    String? personName,
    double? totalAmount,
    double? paidAmount,
    DebtDirection? direction,
    String? note,
    DateTime? createdAt,
    DateTime? dueDate,
    bool clearDueDate = false,
    bool? isSettled,
  }) {
    return DebtModel(
      id: id ?? this.id,
      personName: personName ?? this.personName,
      totalAmount: totalAmount ?? this.totalAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      direction: direction ?? this.direction,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      isSettled: isSettled ?? this.isSettled,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'personName': personName,
      'totalAmount': totalAmount,
      'paidAmount': paidAmount,
      'direction': direction.name,
      'note': note,
      'createdAt': createdAt.toIso8601String(),
      if (dueDate != null) 'dueDate': dueDate!.toIso8601String(),
      'isSettled': isSettled,
    };
  }

  factory DebtModel.fromJson(Map<String, dynamic> json) {
    final total = ((json['totalAmount'] ?? json['total_amount']) as num?)
            ?.toDouble() ??
        0.0;
    final paid = ((json['paidAmount'] ?? json['paid_amount']) as num?)
            ?.toDouble() ??
        0.0;
    final settled = json['isSettled'] == true ||
        json['is_settled'] == true ||
        (total > 0 && paid >= total);

    return DebtModel(
      id: json['id']?.toString() ?? '',
      personName: (json['personName'] ?? json['person_name'])?.toString() ?? '',
      totalAmount: total > 0 ? total : 0.0,
      paidAmount: paid.clamp(0.0, total > 0 ? total : double.infinity),
      direction: DebtDirection.fromString(json['direction']?.toString()),
      note: json['note']?.toString() ?? '',
      createdAt: DateTime.tryParse(
            (json['createdAt'] ?? json['created_at'])?.toString() ?? '',
          ) ??
          DateTime.now(),
      dueDate: (json['dueDate'] ?? json['due_date']) != null
          ? DateTime.tryParse(
              (json['dueDate'] ?? json['due_date']).toString(),
            )
          : null,
      isSettled: settled,
    );
  }
}
