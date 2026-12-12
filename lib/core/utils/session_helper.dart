import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/ai_assistant_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/category_provider.dart';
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

    context
        .read<CategoryProvider>()
        .loadForUser(userId, cloudSyncEnabled: syncEnabled);
    context
        .read<TransactionProvider>()
        .loadForUser(userId, cloudSyncEnabled: syncEnabled);
    context
        .read<BudgetProvider>()
        .loadForUser(userId, cloudSyncEnabled: syncEnabled);
    context.read<AiAssistantProvider>().loadForUser(userId);

    if (syncEnabled) {
      unawaited(syncWithCloud(context));
    }
  }

  /// مزامنة ثنائية الاتجاه بين التخزين المحلي وSupabase.
  static Future<bool> syncWithCloud(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final cloud = context.read<CloudSyncService>();
    final theme = context.read<ThemeProvider>();
    final txProvider = context.read<TransactionProvider>();
    final catProvider = context.read<CategoryProvider>();
    final budgetProvider = context.read<BudgetProvider>();

    if (!auth.isCloudUser || !cloud.isConfigured) {
      return false;
    }

    final userId = auth.activeUserId;
    theme.setSyncStatus(syncing: true, error: null);

    try {
      // 1. سحب بيانات السحابة
      final remote = await cloud.fetchAllUserData(userId);

      // 2. دمج البيانات السحابية مع المحلية وحفظ النتيجة محلياً
      final mergedCats =
          await catProvider.mergeCloudCategories(remote.categories);
      final mergedTxs =
          await txProvider.mergeCloudTransactions(remote.transactions);
      final mergedBudget = await budgetProvider.mergeCloudBudget(remote.budget);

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
    final ai = context.read<AiAssistantProvider>();

    await auth.logout();
    tx.reset();
    budget.reset();
    cats.reset();
    ai.reset();
  }
}
