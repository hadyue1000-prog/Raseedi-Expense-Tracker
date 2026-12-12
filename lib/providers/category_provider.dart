import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../data/repositories/app_repository.dart';
import '../models/category_model.dart';
import '../models/transaction_model.dart';

/// مزوّد التصنيفات المكتوب بصرامة (يدعم المصروفات والدخل مع منع التكرار وحماية التصنيفات الأساسية).
class CategoryProvider extends ChangeNotifier {
  final AppRepository _repository;
  static const _uuid = Uuid();

  String _userId = 'guest';
  List<CategoryModel> _categories = List.of(defaultCategories);

  CategoryProvider(this._repository);

  static const List<CategoryModel> defaultCategories = [
    // ---- تصنيفات المصروفات ----
    CategoryModel(
      id: 'exp_food',
      name: 'أكل',
      iconKey: 'restaurant',
      colorValue: 0xFFFF9800,
      description: 'وجبات، مطاعم، مقاهي',
      type: TransactionType.expense,
    ),
    CategoryModel(
      id: 'exp_transport',
      name: 'مواصلات',
      iconKey: 'directions_bus',
      colorValue: 0xFF2196F3,
      description: 'باص، تاكسي، وقود',
      type: TransactionType.expense,
    ),
    CategoryModel(
      id: 'exp_study',
      name: 'دراسة',
      iconKey: 'school',
      colorValue: 0xFF9C27B0,
      description: 'كتب، ملازم، رسوم جامعية',
      type: TransactionType.expense,
    ),
    CategoryModel(
      id: 'exp_internet',
      name: 'إنترنت',
      iconKey: 'wifi',
      colorValue: 0xFF009688,
      description: 'باقات إنترنت واشتراكات',
      type: TransactionType.expense,
    ),
    CategoryModel(
      id: 'exp_housing',
      name: 'سكن',
      iconKey: 'home',
      colorValue: 0xFF795548,
      description: 'إيجار، فواتير، صيانة',
      type: TransactionType.expense,
    ),
    CategoryModel(
      id: 'exp_other',
      name: 'أخرى',
      iconKey: 'more_horiz',
      colorValue: 0xFF607D8B,
      description: 'مصروفات متنوعة أخرى',
      type: TransactionType.expense,
    ),

    // ---- تصنيفات الدخل ----
    CategoryModel(
      id: 'inc_parents',
      name: 'مصروف والدين',
      iconKey: 'family_restroom',
      colorValue: 0xFF2E9B5F,
      description: 'مصروف شهري من الأهل',
      type: TransactionType.income,
    ),
    CategoryModel(
      id: 'inc_part_time',
      name: 'عمل جزئي',
      iconKey: 'work',
      colorValue: 0xFF1E88E5,
      description: 'راتب، مشاريع حرة، عمل جزئي',
      type: TransactionType.income,
    ),
    CategoryModel(
      id: 'inc_scholarship',
      name: 'منحة دراسية',
      iconKey: 'workspace_premium',
      colorValue: 0xFF8E24AA,
      description: 'منح أو مكافآت جامعية',
      type: TransactionType.income,
    ),
    CategoryModel(
      id: 'inc_prize',
      name: 'جائزة',
      iconKey: 'emoji_events',
      colorValue: 0xFFF57C00,
      description: 'جوائز وهدايا نقدية',
      type: TransactionType.income,
    ),
    CategoryModel(
      id: 'inc_other',
      name: 'أخرى',
      iconKey: 'more_horiz',
      colorValue: 0xFF607D8B,
      description: 'مصادر دخل أخرى',
      type: TransactionType.income,
    ),
  ];

  // ==================== Getters ====================

  List<CategoryModel> get allCategories => List.unmodifiable(_categories);

  List<CategoryModel> get expenseCategories => List.unmodifiable(
        _categories.where((c) => c.type == TransactionType.expense),
      );

  List<CategoryModel> get incomeCategories => List.unmodifiable(
        _categories.where((c) => c.type == TransactionType.income),
      );

  List<CategoryModel> categoriesForType(TransactionType type) =>
      type == TransactionType.income ? incomeCategories : expenseCategories;

  List<String> categoryNamesForType(TransactionType type) =>
      categoriesForType(type).map((c) => c.name).toList();

  CategoryModel? findByName(String name, TransactionType type) {
    final normalized = name.trim().toLowerCase();
    for (final c in _categories) {
      if (c.type == type && c.name.trim().toLowerCase() == normalized) {
        return c;
      }
    }
    return null;
  }

  // ==================== الجلسة ====================

  void loadForUser(String userId) {
    _userId = userId;
    final loaded = _repository.loadCategories(userId);
    if (loaded == null || loaded.isEmpty) {
      _categories = List.of(defaultCategories);
    } else {
      // ضمان وجود تصنيفات الدخل لو جاءت البيانات من نسخة أقدم
      final hasIncome = loaded.any((c) => c.type == TransactionType.income);
      _categories = hasIncome
          ? loaded
          : [
              ...loaded,
              ...defaultCategories
                  .where((c) => c.type == TransactionType.income),
            ];
    }
    notifyListeners();
  }

  void reset() {
    _userId = 'guest';
    _categories = List.of(defaultCategories);
    notifyListeners();
  }

  // ==================== CRUD ====================

  /// يضيف تصنيفاً جديداً. يرجع رسالة خطأ في حال التكرار أو الاسم الفارغ، وnull عند النجاح.
  Future<String?> addCategory({
    required String name,
    required String iconKey,
    required int colorValue,
    required String description,
    required TransactionType type,
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'يرجى إدخال اسم التصنيف';

    final isDuplicate = _categories.any(
      (c) =>
          c.type == type &&
          c.name.trim().toLowerCase() == trimmed.toLowerCase(),
    );
    if (isDuplicate) {
      return 'يوجد تصنيف آخر بنفس الاسم بالفعل';
    }

    final category = CategoryModel(
      id: _uuid.v4(),
      name: trimmed,
      iconKey: iconKey,
      colorValue: colorValue,
      description:
          description.trim().isEmpty ? 'تصنيف مخصص' : description.trim(),
      type: type,
      isCustom: true,
    );

    _categories = [..._categories, category];
    notifyListeners();
    await _repository.saveCategories(_userId, _categories);
    return null;
  }

  /// يعدّل تصنيفاً مخصصاً. يرجع رسالة خطأ عند وجود تكرار، وnull عند النجاح.
  Future<String?> updateCategory(CategoryModel updated) async {
    final index = _categories.indexWhere((c) => c.id == updated.id);
    if (index == -1) return 'التصنيف غير موجود';

    final trimmed = updated.name.trim();
    if (trimmed.isEmpty) return 'يرجى إدخال اسم التصنيف';

    final isDuplicate = _categories.any(
      (c) =>
          c.id != updated.id &&
          c.type == updated.type &&
          c.name.trim().toLowerCase() == trimmed.toLowerCase(),
    );
    if (isDuplicate) {
      return 'يوجد تصنيف آخر بنفس الاسم بالفعل';
    }

    final next = [..._categories];
    next[index] = updated.copyWith(name: trimmed);
    _categories = next;
    notifyListeners();
    await _repository.saveCategories(_userId, _categories);
    return null;
  }

  /// يحذف التصنيف المخصص فقط (يمنع حذف التصنيفات الأساسية).
  Future<bool> deleteCategory(String id) async {
    final index = _categories.indexWhere((c) => c.id == id);
    if (index == -1) return false;
    if (!_categories[index].isCustom) return false;

    _categories = [..._categories]..removeAt(index);
    notifyListeners();
    await _repository.saveCategories(_userId, _categories);
    return true;
  }
}
