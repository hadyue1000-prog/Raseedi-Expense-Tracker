import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../data/repositories/app_repository.dart';
import '../models/recurring_rule.dart';
import '../models/transaction_model.dart';
import '../services/cloud_sync_service.dart';
import 'transaction_provider.dart';

/// مزوّد العمليات المتكررة التلقائية (إيجار، راتب، إنترنت، اشتراكات...).
class RecurringProvider extends ChangeNotifier {
  final AppRepository _repository;
  final CloudSyncService _cloud;
  static const _uuid = Uuid();

  String _userId = 'guest';
  bool _cloudSyncEnabled = false;
  List<RecurringRule> _rules = [];

  RecurringProvider(
    this._repository, {
    CloudSyncService? cloudSyncService,
  }) : _cloud = cloudSyncService ?? SupabaseCloudSyncService();

  List<RecurringRule> get rules => List.unmodifiable(_rules);

  List<RecurringRule> get activeRules =>
      List.unmodifiable(_rules.where((r) => r.isActive));

  int get dueCount {
    final now = DateTime.now();
    return _rules.where((r) => r.isDueBy(now)).length;
  }

  void loadForUser(String userId, {bool cloudSyncEnabled = false}) {
    _userId = userId;
    _cloudSyncEnabled = cloudSyncEnabled;
    _rules = _repository.loadRecurringRules(userId)
      ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
    notifyListeners();
  }

  Future<List<RecurringRule>> mergeCloudRules(
    List<RecurringRule> cloudItems, {
    Set<String> excludedIds = const {},
  }) async {
    final map = <String, RecurringRule>{
      for (final r in _rules) r.id: r,
    };
    for (final remote in cloudItems) {
      if (excludedIds.contains(remote.id)) continue;
      map[remote.id] = remote;
    }
    _rules = map.values.toList()
      ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
    notifyListeners();
    await _repository.saveRecurringRules(_userId, _rules);
    return _rules;
  }

  void reset() {
    _userId = 'guest';
    _cloudSyncEnabled = false;
    _rules = [];
    notifyListeners();
  }

  Future<void> addRule({
    required String title,
    required double amount,
    required String category,
    required TransactionType type,
    required RecurringFrequency frequency,
    required DateTime nextDueDate,
    String note = '',
  }) async {
    final rule = RecurringRule(
      id: _uuid.v4(),
      title: title.trim(),
      amount: double.parse(amount.toStringAsFixed(2)),
      category: category,
      note: note.trim(),
      type: type,
      frequency: frequency,
      nextDueDate: nextDueDate,
    );
    _rules = [..._rules, rule]
      ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
    notifyListeners();
    await _repository.removePendingDelete(_userId, 'rec', rule.id);
    await _repository.saveRecurringRules(_userId, _rules);
    if (_cloudSyncEnabled && _cloud.isConfigured) {
      try {
        await _cloud.upsertRecurringRule(_userId, rule);
      } catch (_) {}
    }
  }

  Future<void> updateRule(RecurringRule updated) async {
    final idx = _rules.indexWhere((r) => r.id == updated.id);
    if (idx == -1) return;
    final next = [..._rules];
    next[idx] = updated;
    next.sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
    _rules = next;
    notifyListeners();
    await _repository.saveRecurringRules(_userId, _rules);
    if (_cloudSyncEnabled && _cloud.isConfigured) {
      try {
        await _cloud.upsertRecurringRule(_userId, updated);
      } catch (_) {}
    }
  }

  Future<void> toggleActive(String id) async {
    final idx = _rules.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    await updateRule(_rules[idx].copyWith(isActive: !_rules[idx].isActive));
  }

  Future<void> deleteRule(String id) async {
    final idx = _rules.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    _rules = [..._rules]..removeAt(idx);
    notifyListeners();
    await _repository.saveRecurringRules(_userId, _rules);
    if (_cloudSyncEnabled && _cloud.isConfigured) {
      try {
        await _cloud.deleteRecurringRule(_userId, id);
      } catch (_) {
        await _repository.addPendingDelete(_userId, 'rec', id);
      }
    } else if (_cloudSyncEnabled) {
      await _repository.addPendingDelete(_userId, 'rec', id);
    }
  }

  /// تنفيذ قاعدة متكررة يدوياً الآن وتقديم موعد الاستحقاق التالي.
  Future<void> runRuleNow(
    String id,
    TransactionProvider transactionProvider,
  ) async {
    final idx = _rules.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final rule = _rules[idx];
    final now = DateTime.now();

    await transactionProvider.addTransaction(
      TransactionModel(
        id: _uuid.v4(),
        title: rule.title,
        amount: rule.amount,
        category: rule.category,
        note: rule.note,
        type: rule.type,
        date: now,
      ),
    );

    final nextDate = rule.computeNextOccurrence(
      rule.nextDueDate.isAfter(now) ? rule.nextDueDate : now,
    );
    await updateRule(rule.copyWith(nextDueDate: nextDate));
  }

  /// يولّد جميع العمليات المتكررة المستحقة حتى اليوم تلقائياً (بحد أقصى 12 دورة للقاعدة الواحدة).
  Future<int> processDueRules(
    TransactionProvider transactionProvider, {
    DateTime? now,
  }) async {
    final refNow = now ?? DateTime.now();
    int generated = 0;
    bool changed = false;
    final updatedRules = <RecurringRule>[];

    for (final rule in _rules) {
      var current = rule;
      int guard = 0;
      while (current.isDueBy(refNow) && guard < 12) {
        await transactionProvider.addTransaction(
          TransactionModel(
            id: _uuid.v4(),
            title: current.title,
            amount: current.amount,
            category: current.category,
            note: current.note,
            type: current.type,
            date: current.nextDueDate,
          ),
        );
        current = current.copyWith(
          nextDueDate: current.computeNextOccurrence(current.nextDueDate),
        );
        generated++;
        guard++;
        changed = true;
      }
      updatedRules.add(current);
    }

    if (changed) {
      updatedRules.sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
      _rules = updatedRules;
      notifyListeners();
      await _repository.saveRecurringRules(_userId, _rules);
      if (_cloudSyncEnabled && _cloud.isConfigured) {
        for (final r in _rules) {
          try {
            await _cloud.upsertRecurringRule(_userId, r);
          } catch (_) {}
        }
      }
    }

    return generated;
  }
}
