import '../core/utils/currency_formatter.dart';
import 'transaction_model.dart';

/// عملية مالية مستخرجة من رسالة المستخدم بواسطة محرك رصيدي المحلي الذكي.
class ParsedTransaction {
  final String id;
  final TransactionType type;
  final double amount;
  final String category;
  final String title;
  final String note;
  final DateTime? date;
  final bool isSaved;

  const ParsedTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.title,
    required this.note,
    this.date,
    this.isSaved = false,
  });

  ParsedTransaction copyWith({
    String? id,
    TransactionType? type,
    double? amount,
    String? category,
    String? title,
    String? note,
    DateTime? date,
    bool? isSaved,
  }) {
    return ParsedTransaction(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      title: title ?? this.title,
      note: note ?? this.note,
      date: date ?? this.date,
      isSaved: isSaved ?? this.isSaved,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type.name,
      'amount': amount,
      'category': category,
      'title': title,
      'note': note,
      if (date != null) 'date': date!.toIso8601String(),
      'isSaved': isSaved,
    };
  }

  /// تحليل دفاعي يمنع انهيار TypeError إذا كان المبلغ نصاً أو null.
  static ParsedTransaction? tryFromJson(
    dynamic raw, {
    required String fallbackId,
  }) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);

    final rawAmount = map['amount'];
    double? amount;
    if (rawAmount is num) {
      amount = rawAmount.toDouble();
    } else if (rawAmount is String) {
      amount = CurrencyFormatter.parseAmount(rawAmount);
    }

    if (amount == null || amount <= 0 || amount.isNaN || amount.isInfinite) {
      return null;
    }

    final type = TransactionType.fromString(map['type']?.toString());
    final category = (map['category']?.toString().trim().isNotEmpty ?? false)
        ? map['category'].toString().trim()
        : 'أخرى';
    final note = map['note']?.toString().trim() ?? '';
    final rawTitle = map['title']?.toString().trim() ?? '';
    final title = rawTitle.isNotEmpty
        ? rawTitle
        : (note.isNotEmpty ? note : category);
    final parsedDate = map['date'] != null
        ? DateTime.tryParse(map['date'].toString())
        : null;

    return ParsedTransaction(
      id: map['id']?.toString().isNotEmpty == true
          ? map['id'].toString()
          : fallbackId,
      type: type,
      amount: double.parse(amount.toStringAsFixed(2)),
      category: category,
      title: title,
      note: note,
      date: parsedDate,
      isSaved: map['isSaved'] == true,
    );
  }
}

/// نموذج رسالة واحدة في المحادثة مع المساعد المالي المحلي.
class ChatMessage {
  final String id;
  final String text;
  final bool isUser;
  final List<ParsedTransaction> parsedTransactions;
  final DateTime timestamp;

  ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    this.parsedTransactions = const [],
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  ChatMessage copyWith({
    String? text,
    List<ParsedTransaction>? parsedTransactions,
  }) {
    return ChatMessage(
      id: id,
      text: text ?? this.text,
      isUser: isUser,
      parsedTransactions: parsedTransactions ?? this.parsedTransactions,
      timestamp: timestamp,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'text': text,
      'isUser': isUser,
      'parsedTransactions':
          parsedTransactions.map((t) => t.toJson()).toList(),
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawList = json['parsedTransactions'];
    final parsed = <ParsedTransaction>[];
    if (rawList is List) {
      for (int i = 0; i < rawList.length; i++) {
        final item = ParsedTransaction.tryFromJson(
          rawList[i],
          fallbackId: '${json['id']}_$i',
        );
        if (item != null) parsed.add(item);
      }
    }

    return ChatMessage(
      id: json['id']?.toString() ?? '',
      text: json['text']?.toString() ?? '',
      isUser: json['isUser'] == true,
      parsedTransactions: parsed,
      timestamp:
          DateTime.tryParse(json['timestamp']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
