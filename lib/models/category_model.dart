import 'package:flutter/material.dart';
import 'transaction_model.dart';

/// خريطة أيقونات ثابتة لضمان توافق التطبيق مع Icon Tree-Shaking عند بناء Release.
class CategoryIcons {
  CategoryIcons._();

  static const Map<String, IconData> all = {
    'restaurant': Icons.restaurant,
    'directions_bus': Icons.directions_bus,
    'school': Icons.school,
    'wifi': Icons.wifi,
    'home': Icons.home,
    'more_horiz': Icons.more_horiz,
    'shopping_bag': Icons.shopping_bag,
    'sports_esports': Icons.sports_esports,
    'local_hospital': Icons.local_hospital,
    'fitness_center': Icons.fitness_center,
    'music_note': Icons.music_note,
    'movie': Icons.movie,
    'flight': Icons.flight,
    'coffee': Icons.coffee,
    'pets': Icons.pets,
    'celebration': Icons.celebration,
    'build': Icons.build,
    'work': Icons.work,
    'card_giftcard': Icons.card_giftcard,
    'phone_android': Icons.phone_android,
    'attach_money': Icons.attach_money,
    'star': Icons.star,
    'family_restroom': Icons.family_restroom,
    'workspace_premium': Icons.workspace_premium,
    'emoji_events': Icons.emoji_events,
    'account_balance': Icons.account_balance,
  };

  static IconData resolve(String key) => all[key] ?? Icons.category;
}

/// نموذج تصنيف مالي (للمصروفات أو للدخل) مكتوب بصرامة وقابل للحفظ.
class CategoryModel {
  final String id;
  final String name;
  final String iconKey;
  final int colorValue;
  final String description;
  final TransactionType type;
  final bool isCustom;

  const CategoryModel({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.colorValue,
    required this.description,
    required this.type,
    this.isCustom = false,
  });

  IconData get icon => CategoryIcons.resolve(iconKey);
  Color get color => Color(colorValue);

  CategoryModel copyWith({
    String? id,
    String? name,
    String? iconKey,
    int? colorValue,
    String? description,
    TransactionType? type,
    bool? isCustom,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      iconKey: iconKey ?? this.iconKey,
      colorValue: colorValue ?? this.colorValue,
      description: description ?? this.description,
      type: type ?? this.type,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'iconKey': iconKey,
      'colorValue': colorValue,
      'description': description,
      'type': type.name,
      'isCustom': isCustom,
    };
  }

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      iconKey: json['iconKey']?.toString() ?? 'more_horiz',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF607D8B,
      description: json['description']?.toString() ?? '',
      type: TransactionType.fromString(json['type']?.toString()),
      isCustom: json['isCustom'] == true,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CategoryModel &&
        other.id == id &&
        other.name == name &&
        other.iconKey == iconKey &&
        other.colorValue == colorValue &&
        other.description == description &&
        other.type == type &&
        other.isCustom == isCustom;
  }

  @override
  int get hashCode =>
      Object.hash(id, name, iconKey, colorValue, description, type, isCustom);
}
