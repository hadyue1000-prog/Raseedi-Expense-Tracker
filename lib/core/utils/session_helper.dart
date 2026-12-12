import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/ai_assistant_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/category_provider.dart';
import '../../providers/transaction_provider.dart';

/// منسّق تحميل وتفريغ المزودات المرتبطة بحساب المستخدم لضمان عزل البيانات بين الحسابات.
class SessionHelper {
  SessionHelper._();

  static void loadAllForUser(BuildContext context, String userId) {
    context.read<CategoryProvider>().loadForUser(userId);
    context.read<TransactionProvider>().loadForUser(userId);
    context.read<BudgetProvider>().loadForUser(userId);
    context.read<AiAssistantProvider>().loadForUser(userId);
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
