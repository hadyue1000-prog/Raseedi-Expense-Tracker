import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../data/repositories/app_repository.dart';
import '../models/debt_model.dart';
import '../models/transaction_model.dart';
import '../services/cloud_sync_service.dart';
import 'transaction_provider.dart';

/// مزوّد إدارة الديون والسلف (لـي / علـيّ) مع السداد الجزئي والكلي والمزامنة السحابية.
class DebtProvider extends ChangeNotifier {
  final AppRepository _repository;
  final CloudSyncService _cloud;
  static const _uuid = Uuid();

  String _userId = 'guest';
  bool _cloudSyncEnabled = false;
  List<DebtModel> _debts = [];

  DebtProvider(
    this._repository, {
    CloudSyncService? cloudSyncService,
  }) : _cloud = cloudSyncService ?? SupabaseCloudSyncService();

  List<DebtModel> get debts => List.unmodifiable(_debts);

  List<DebtModel> get activeDebts =>
      List.unmodifiable(_debts.where((d) => !d.isSettled));

  List<DebtModel> get settledDebts =>
      List.unmodifiable(_debts.where((d) => d.isSettled));

  double get totalOwedToMe => _round(
        _debts
            .where((d) => !d.isSettled && d.direction == DebtDirection.owedToMe)
            .fold<double>(0, (s, d) => s + d.remainingAmount),
      );

  double get totalOwedByMe => _round(
        _debts
            .where((d) => !d.isSettled && d.direction == DebtDirection.owedByMe)
            .fold<double>(0, (s, d) => s + d.remainingAmount),
      );

  double get netDebtPosition => _round(totalOwedToMe - totalOwedByMe);

  void loadForUser(String userId, {bool cloudSyncEnabled = false}) {
    _userId = userId;
    _cloudSyncEnabled = cloudSyncEnabled;
    _debts = _repository.loadDebts(userId)
      ..sort((a, b) {
        if (a.isSettled != b.isSettled) return a.isSettled ? 1 : -1;
        return b.createdAt.compareTo(a.createdAt);
      });
    notifyListeners();
  }

  Future<List<DebtModel>> mergeCloudDebts(
    List<DebtModel> cloudItems, {
    Set<String> excludedIds = const {},
  }) async {
    final map = <String, DebtModel>{
      for (final d in _debts) d.id: d,
    };
    for (final remote in cloudItems) {
      if (excludedIds.contains(remote.id)) continue;
      map[remote.id] = remote;
    }
    _debts = map.values.toList()
      ..sort((a, b) {
        if (a.isSettled != b.isSettled) return a.isSettled ? 1 : -1;
        return b.createdAt.compareTo(a.createdAt);
      });
    notifyListeners();
    await _repository.saveDebts(_userId, _debts);
    return _debts;
  }

  void reset() {
    _userId = 'guest';
    _cloudSyncEnabled = false;
    _debts = [];
    notifyListeners();
  }

  Future<void> addDebt({
    required String personName,
    required double totalAmount,
    required DebtDirection direction,
    String note = '',
    DateTime? dueDate,
  }) async {
    final debt = DebtModel(
      id: _uuid.v4(),
      personName: personName.trim(),
      totalAmount: _round(totalAmount),
      direction: direction,
      note: note.trim(),
      createdAt: DateTime.now(),
      dueDate: dueDate,
    );
    _debts = [debt, ..._debts];
    notifyListeners();
    await _repository.removePendingDelete(_userId, 'debt', debt.id);
    await _repository.saveDebts(_userId, _debts);
    if (_cloudSyncEnabled && _cloud.isConfigured) {
      try {
        await _cloud.upsertDebt(_userId, debt);
      } catch (_) {}
    }
  }

  Future<void> updateDebt(DebtModel updated) async {
    final idx = _debts.indexWhere((d) => d.id == updated.id);
    if (idx == -1) return;
    final next = [..._debts];
    next[idx] = updated;
    _debts = next;
    notifyListeners();
    await _repository.saveDebts(_userId, _debts);
    if (_cloudSyncEnabled && _cloud.isConfigured) {
      try {
        await _cloud.upsertDebt(_userId, updated);
      } catch (_) {}
    }
  }

  /// يسجّل دفعة جزئية أو تسوية كاملة للدين، مع خيار تسجيلها تلقائياً في العمليات والرصيد.
  Future<void> recordPayment({
    required String debtId,
    required double paymentAmount,
    bool recordAsTransaction = true,
    TransactionProvider? transactionProvider,
    bool isArabic = true,
  }) async {
    final idx = _debts.indexWhere((d) => d.id == debtId);
    if (idx == -1 || paymentAmount <= 0) return;

    final current = _debts[idx];
    final effectivePay = paymentAmount > current.remainingAmount
        ? current.remainingAmount
        : _round(paymentAmount);
    if (effectivePay <= 0) return;

    final newPaid = _round(current.paidAmount + effectivePay);
    final settled = newPaid >= current.totalAmount - 0.009;
    final updated = current.copyWith(
      paidAmount: settled ? current.totalAmount : newPaid,
      isSettled: settled,
    );

    await updateDebt(updated);

    if (recordAsTransaction && transactionProvider != null) {
      final isIncoming = current.direction == DebtDirection.owedToMe;
      final title = isIncoming
          ? (isArabic
              ? 'استرداد دين من ${current.personName}'
              : 'Debt repaid by ${current.personName}')
          : (isArabic
              ? 'سداد دين لـ ${current.personName}'
              : 'Debt paid to ${current.personName}');

      await transactionProvider.addTransaction(
        TransactionModel(
          id: _uuid.v4(),
          title: title,
          amount: effectivePay,
          category: 'أخرى',
          note: current.note,
          type: isIncoming ? TransactionType.income : TransactionType.expense,
          date: DateTime.now(),
        ),
      );
    }
  }

  Future<void> deleteDebt(String id) async {
    final idx = _debts.indexWhere((d) => d.id == id);
    if (idx == -1) return;
    _debts = [..._debts]..removeAt(idx);
    notifyListeners();
    await _repository.saveDebts(_userId, _debts);
    if (_cloudSyncEnabled && _cloud.isConfigured) {
      try {
        await _cloud.deleteDebt(_userId, id);
      } catch (_) {
        await _repository.addPendingDelete(_userId, 'debt', id);
      }
    } else if (_cloudSyncEnabled) {
      await _repository.addPendingDelete(_userId, 'debt', id);
    }
  }

  double _round(double v) => double.parse(v.toStringAsFixed(2));
}
