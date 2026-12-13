import 'package:flutter/material.dart';
import '../core/utils/date_formatter.dart';
import '../data/repositories/app_repository.dart';
import '../models/transaction_model.dart';
import '../services/cloud_sync_service.dart';

class MonthlySummary {
  final DateTime month;
  final double income;
  final double expense;

  const MonthlySummary({
    required this.month,
    required this.income,
    required this.expense,
  });
}

/// مزوّد العمليات المالية مع الحفظ المحلي الفوري والمزامنة السحابية الاختيارية.
class TransactionProvider extends ChangeNotifier {
  final AppRepository _repository;
  final CloudSyncService _cloud;

  String _userId = 'guest';
  bool _cloudSyncEnabled = false;
  List<TransactionModel> _transactions = [];

  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  String _searchQuery = '';
  TransactionType? _typeFilter;
  String? _categoryFilter;
  bool _filterBySelectedMonth = true;

  TransactionProvider(
    this._repository, {
    CloudSyncService? cloudSyncService,
  }) : _cloud = cloudSyncService ?? SupabaseCloudSyncService();

  // ==================== Getters ====================

  List<TransactionModel> get transactions => List.unmodifiable(_transactions);
  DateTime get selectedMonth => _selectedMonth;
  String get searchQuery => _searchQuery;
  TransactionType? get typeFilter => _typeFilter;
  String? get categoryFilter => _categoryFilter;
  bool get filterBySelectedMonth => _filterBySelectedMonth;

  // ==================== إدارة الجلسة ====================

  void loadForUser(String userId, {bool cloudSyncEnabled = false}) {
    _userId = userId;
    _cloudSyncEnabled = cloudSyncEnabled;
    _transactions = _repository.loadTransactions(userId)
      ..sort((a, b) => b.date.compareTo(a.date));
    _resetFiltersOnly();
    notifyListeners();
  }

  /// دمج بيانات السحابة مع البيانات المحلية مع استبعاد المعرّفات المحذوفة محلياً.
  Future<List<TransactionModel>> mergeCloudTransactions(
    List<TransactionModel> cloudItems, {
    Set<String> excludedIds = const {},
  }) async {
    final map = <String, TransactionModel>{};
    for (final local in _transactions) {
      map[local.id] = local;
    }
    for (final remote in cloudItems) {
      if (excludedIds.contains(remote.id)) continue;
      map[remote.id] = remote;
    }
    _transactions = map.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
    await _repository.saveTransactions(_userId, _transactions);
    return _transactions;
  }

  void reset() {
    _userId = 'guest';
    _cloudSyncEnabled = false;
    _transactions = [];
    _resetFiltersOnly();
    notifyListeners();
  }

  void _resetFiltersOnly() {
    _searchQuery = '';
    _typeFilter = null;
    _categoryFilter = null;
    _filterBySelectedMonth = true;
    _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  }

  // ==================== الفلاتر والشهر ====================

  void setSelectedMonth(DateTime month) {
    _selectedMonth = DateTime(month.year, month.month);
    notifyListeners();
  }

  void previousMonth() {
    _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
    notifyListeners();
  }

  void nextMonth() {
    _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
    notifyListeners();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  void setTypeFilter(TransactionType? type) {
    if (_typeFilter == type) return;
    _typeFilter = type;
    notifyListeners();
  }

  void setCategoryFilter(String? category) {
    if (_categoryFilter == category) return;
    _categoryFilter = category;
    notifyListeners();
  }

  void setFilterBySelectedMonth(bool enabled) {
    if (_filterBySelectedMonth == enabled) return;
    _filterBySelectedMonth = enabled;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _typeFilter = null;
    _categoryFilter = null;
    notifyListeners();
  }

  /// العمليات المفلترة (حسب الشهر/النوع/التصنيف/البحث في العنوان والتصنيف والملاحظة).
  List<TransactionModel> get filteredTransactions {
    final query = _searchQuery.trim().toLowerCase();
    return _transactions.where((t) {
      if (_filterBySelectedMonth &&
          !DateFormatter.isSameMonth(t.date, _selectedMonth)) {
        return false;
      }
      if (_typeFilter != null && t.type != _typeFilter) {
        return false;
      }
      if (_categoryFilter != null &&
          _categoryFilter!.isNotEmpty &&
          t.category != _categoryFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchesTitle = t.title.toLowerCase().contains(query);
        final matchesCategory = t.category.toLowerCase().contains(query);
        final matchesNote = t.note.toLowerCase().contains(query);
        if (!matchesTitle && !matchesCategory && !matchesNote) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  List<TransactionModel> getTransactionsForMonth(DateTime month) {
    return _transactions
        .where((t) => DateFormatter.isSameMonth(t.date, month))
        .toList();
  }

  // ==================== CRUD ====================

  Future<void> addTransaction(TransactionModel transaction) async {
    _transactions = [..._transactions, transaction]
      ..sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
    await _repository.removePendingDelete(_userId, 'tx', transaction.id);
    await _repository.saveTransactions(_userId, _transactions);
    if (_cloudSyncEnabled && _cloud.isConfigured) {
      try {
        await _cloud.upsertTransaction(_userId, transaction);
      } catch (_) {}
    }
  }

  Future<void> updateTransaction(TransactionModel updated) async {
    final index = _transactions.indexWhere((t) => t.id == updated.id);
    if (index == -1) return;
    final next = [..._transactions];
    next[index] = updated;
    next.sort((a, b) => b.date.compareTo(a.date));
    _transactions = next;
    notifyListeners();
    await _repository.saveTransactions(_userId, _transactions);
    if (_cloudSyncEnabled && _cloud.isConfigured) {
      try {
        await _cloud.upsertTransaction(_userId, updated);
      } catch (_) {}
    }
  }

  /// يحذف العملية ويعيدها لإتاحة زر "تراجع" (Undo).
  /// يستدعي notifyListeners() بشكل فوري لتجنّب خطأ Dismissible في Flutter.
  /// يحفظ المعرّف في طابور الحذف الأوفلاين إذا فشل الحذف السحابي لمنع عودتها عند المزامنة.
  Future<TransactionModel?> deleteTransaction(String id) async {
    final index = _transactions.indexWhere((t) => t.id == id);
    if (index == -1) return null;
    final removed = _transactions[index];
    _transactions = [..._transactions]..removeAt(index);
    notifyListeners();
    await _repository.saveTransactions(_userId, _transactions);
    if (_cloudSyncEnabled && _cloud.isConfigured) {
      try {
        await _cloud.deleteTransaction(_userId, id);
      } catch (_) {
        await _repository.addPendingDelete(_userId, 'tx', id);
      }
    } else if (_cloudSyncEnabled) {
      await _repository.addPendingDelete(_userId, 'tx', id);
    }
    return removed;
  }

  Future<void> restoreTransaction(TransactionModel transaction) async {
    if (_transactions.any((t) => t.id == transaction.id)) return;
    await addTransaction(transaction);
  }

  Future<void> reassignCategory(String oldName, String newName) async {
    bool changed = false;
    final updated = _transactions.map((t) {
      if (t.category == oldName) {
        changed = true;
        return t.copyWith(category: newName);
      }
      return t;
    }).toList();

    if (changed) {
      _transactions = updated;
      notifyListeners();
      await _repository.saveTransactions(_userId, _transactions);
    }
  }

  // ==================== الحسابات والإحصائيات ====================

  double getTotalIncome() => _sumByType(_transactions, TransactionType.income);

  double getTotalExpense() =>
      _sumByType(_transactions, TransactionType.expense);

  /// الرصيد الإجمالي التراكمي للحساب.
  double getBalance() => _round(getTotalIncome() - getTotalExpense());

  double getMonthlyIncome([DateTime? month]) {
    final target = month ?? _selectedMonth;
    return _sumByType(getTransactionsForMonth(target), TransactionType.income);
  }

  double getMonthlyExpense([DateTime? month]) {
    final target = month ?? _selectedMonth;
    return _sumByType(getTransactionsForMonth(target), TransactionType.expense);
  }

  double getMonthlyNet([DateTime? month]) {
    final target = month ?? _selectedMonth;
    return _round(getMonthlyIncome(target) - getMonthlyExpense(target));
  }

  int getMonthlyIncomeCount([DateTime? month]) {
    final target = month ?? _selectedMonth;
    return getTransactionsForMonth(target)
        .where((t) => t.type == TransactionType.income)
        .length;
  }

  int getMonthlyExpenseCount([DateTime? month]) {
    final target = month ?? _selectedMonth;
    return getTransactionsForMonth(target)
        .where((t) => t.type == TransactionType.expense)
        .length;
  }

  double getBiggestExpense([DateTime? month]) {
    final list = month != null ? getTransactionsForMonth(month) : _transactions;
    double biggest = 0;
    for (final t in list) {
      if (t.type == TransactionType.expense && t.amount > biggest) {
        biggest = t.amount;
      }
    }
    return biggest;
  }

  /// معدل الصرف اليومي خلال الشهر المحدد.
  double getMonthlyDailyAverageExpense([DateTime? month]) {
    final target = month ?? _selectedMonth;
    final total = getMonthlyExpense(target);
    if (total <= 0) return 0;

    final now = DateTime.now();
    final int daysElapsed;
    if (DateFormatter.isSameMonth(target, now)) {
      daysElapsed = now.day;
    } else {
      daysElapsed = DateTime(target.year, target.month + 1, 0).day;
    }
    return _round(total / (daysElapsed > 0 ? daysElapsed : 1));
  }

  /// توزيع المصروفات حسب التصنيف (مرتبة تنازلياً من الأعلى للأقل).
  Map<String, double> getExpenseByCategory([DateTime? month]) =>
      _totalsByCategory(TransactionType.expense, month);

  /// توزيع الدخل حسب التصنيف (مرتبة تنازلياً من الأعلى للأقل).
  Map<String, double> getIncomeByCategory([DateTime? month]) =>
      _totalsByCategory(TransactionType.income, month);

  Map<String, double> _totalsByCategory(TransactionType type, DateTime? month) {
    final target = month ?? _selectedMonth;
    final list = getTransactionsForMonth(target).where((t) => t.type == type);
    final totals = <String, double>{};
    for (final t in list) {
      totals[t.category] = _round((totals[t.category] ?? 0) + t.amount);
    }
    final sortedEntries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map<String, double>.fromEntries(sortedEntries);
  }

  /// مقارنة آخر N أشهر (من الأقدم للأحدث للعرض في الرسم البياني).
  List<MonthlySummary> getLastMonthsComparison({
    int count = 6,
    DateTime? anchorMonth,
  }) {
    final anchor = anchorMonth ?? _selectedMonth;
    final list = <MonthlySummary>[];
    for (int i = count - 1; i >= 0; i--) {
      final m = DateTime(anchor.year, anchor.month - i);
      list.add(
        MonthlySummary(
          month: m,
          income: getMonthlyIncome(m),
          expense: getMonthlyExpense(m),
        ),
      );
    }
    return list;
  }

  double _sumByType(List<TransactionModel> list, TransactionType type) {
    double total = 0;
    for (final t in list) {
      if (t.type == type) total += t.amount;
    }
    return _round(total);
  }

  double _round(double v) => double.parse(v.toStringAsFixed(2));
}
