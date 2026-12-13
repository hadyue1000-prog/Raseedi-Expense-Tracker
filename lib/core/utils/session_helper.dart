import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../data/repositories/app_repository.dart';
import '../../providers/ai_assistant_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/debt_provider.dart';
import '../../providers/recurring_provider.dart';
import '../../providers/theme_provider.dart';
import '../../providers/transaction_provider.dart';
import '../../services/cloud_sync_service.dart';
import '../utils/currency_formatter.dart';

/// منسّق تحميل وعزل ومزامنة البيانات محلياً وسحابياً (Offline-First + Supabase Sync).
class SessionHelper {
  SessionHelper._();

  static void loadAllForUser(
    BuildContext context,
    String userId, {
    bool isCloudUser = false,
  }) {
    final cloud = context.read<CloudSyncService>();
    final syncEnabled = isCloudUser && cloud.isConfigured;

    final catProvider = context.read<CategoryProvider>();
    final txProvider = context.read<TransactionProvider>();
    final budgetProvider = context.read<BudgetProvider>();
    final debtProvider = context.read<DebtProvider>();
    final recurringProvider = context.read<RecurringProvider>();
    final aiProvider = context.read<AiAssistantProvider>();

    catProvider.loadForUser(userId, cloudSyncEnabled: syncEnabled);
    txProvider.loadForUser(userId, cloudSyncEnabled: syncEnabled);
    budgetProvider.loadForUser(userId, cloudSyncEnabled: syncEnabled);
    debtProvider.loadForUser(userId, cloudSyncEnabled: syncEnabled);
    recurringProvider.loadForUser(userId, cloudSyncEnabled: syncEnabled);
    aiProvider.loadForUser(userId);

    // توليد أي عمليات متكررة مستحقة حتى اليوم تلقائياً
    unawaited(recurringProvider.processDueRules(txProvider));

    if (syncEnabled) {
      unawaited(syncWithCloud(context));
    }
  }

  /// مزامنة ثنائية الاتجاه بين التخزين المحلي وSupabase مع تفريغ طابور الحذف الأوفلاين أولاً.
  static Future<bool> syncWithCloud(BuildContext context) async {
    final repo = context.read<AppRepository>();
    final auth = context.read<AuthProvider>();
    final cloud = context.read<CloudSyncService>();
    final theme = context.read<ThemeProvider>();
    final txProvider = context.read<TransactionProvider>();
    final catProvider = context.read<CategoryProvider>();
    final budgetProvider = context.read<BudgetProvider>();
    final debtProvider = context.read<DebtProvider>();
    final recurringProvider = context.read<RecurringProvider>();

    if (!auth.isCloudUser || !cloud.isConfigured) {
      return false;
    }

    final userId = auth.activeUserId;
    theme.setSyncStatus(syncing: true, error: null);

    try {
      // 0. تنفيذ الحذوفات المؤجلة (التي تمت أثناء انقطاع الإنترنت) قبل السحب
      final pendingTxDels = await _flushDeletes(
        repo,
        userId,
        'tx',
        (id) => cloud.deleteTransaction(userId, id),
      );
      final pendingCatDels = await _flushDeletes(
        repo,
        userId,
        'cat',
        (id) => cloud.deleteCategory(userId, id),
      );
      final pendingDebtDels = await _flushDeletes(
        repo,
        userId,
        'debt',
        (id) => cloud.deleteDebt(userId, id),
      );
      final pendingRecDels = await _flushDeletes(
        repo,
        userId,
        'rec',
        (id) => cloud.deleteRecurringRule(userId, id),
      );

      // 1. سحب بيانات السحابة
      final remote = await cloud.fetchAllUserData(userId);

      // 2. دمج البيانات السحابية مع المحلية مع استبعاد أي عنصر محذوف محلياً
      final mergedCats = await catProvider.mergeCloudCategories(
        remote.categories,
        excludedIds: pendingCatDels,
      );
      final mergedTxs = await txProvider.mergeCloudTransactions(
        remote.transactions,
        excludedIds: pendingTxDels,
      );
      final mergedBudget = await budgetProvider.mergeCloudBudget(remote.budget);
      final mergedDebts = await debtProvider.mergeCloudDebts(
        remote.debts,
        excludedIds: pendingDebtDels,
      );
      final mergedRecs = await recurringProvider.mergeCloudRules(
        remote.recurringRules,
        excludedIds: pendingRecDels,
      );

      if (remote.currencyCode != null && remote.currencyCode!.isNotEmpty) {
        await theme.setCurrency(AppCurrency.fromCode(remote.currencyCode));
      }

      // 3. رفع أي بيانات محلية مدمجة إلى السحابة لضمان التطابق الكامل
      await cloud.pushAllUserData(
        userId,
        CloudSnapshot(
          transactions: mergedTxs,
          categories: mergedCats,
          budget: mergedBudget,
          debts: mergedDebts,
          recurringRules: mergedRecs,
          currencyCode: theme.currency.code,
        ),
      );

      theme.setSyncStatus(
        syncing: false,
        syncedAt: DateTime.now(),
        error: null,
      );
      return true;
    } catch (e) {
      theme.setSyncStatus(syncing: false, error: e.toString());
      return false;
    }
  }

  /// يحاول حذف المعرّفات المؤجلة على السحابة ويعيد أي معرّف لم يُحذف بعد.
  static Future<Set<String>> _flushDeletes(
    AppRepository repo,
    String userId,
    String bucket,
    Future<void> Function(String id) deleteAction,
  ) async {
    final pending = repo.loadPendingDeletes(userId, bucket);
    if (pending.isEmpty) return const {};

    final remaining = <String>{};
    for (final id in pending) {
      try {
        await deleteAction(id);
      } catch (_) {
        remaining.add(id);
      }
    }
    await repo.savePendingDeletes(userId, bucket, remaining);
    return remaining;
  }

  static void syncCurrencyPreference(BuildContext context, String currencyCode) {
    final auth = context.read<AuthProvider>();
    final cloud = context.read<CloudSyncService>();
    if (!auth.isCloudUser || !cloud.isConfigured) return;
    unawaited(
      cloud
          .updateProfile(
            userId: auth.activeUserId,
            name: auth.userName,
            role: auth.userRole,
            currencyCode: currencyCode,
          )
          .catchError((_) {}),
    );
  }

  static Future<void> logoutAndClear(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final tx = context.read<TransactionProvider>();
    final budget = context.read<BudgetProvider>();
    final cats = context.read<CategoryProvider>();
    final debts = context.read<DebtProvider>();
    final recs = context.read<RecurringProvider>();
    final ai = context.read<AiAssistantProvider>();

    await auth.logout();
    tx.reset();
    budget.reset();
    cats.reset();
    debts.reset();
    recs.reset();
    ai.reset();
  }
}
