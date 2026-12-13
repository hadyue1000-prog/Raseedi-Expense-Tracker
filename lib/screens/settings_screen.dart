import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/csv_exporter.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import '../core/utils/file_export_helper.dart';
import '../core/utils/session_helper.dart';
import '../data/repositories/app_repository.dart';
import '../providers/ai_assistant_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/debt_provider.dart';
import '../providers/recurring_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import 'budget_screen.dart';
import 'categories_screen.dart';
import 'debts_screen.dart';
import 'login_screen.dart';
import 'pin_lock_screen.dart';
import 'profile_screen.dart';
import 'recurring_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final themeProvider = context.watch<ThemeProvider>();
    final authProvider = context.watch<AuthProvider>();
    final debtProvider = context.watch<DebtProvider>();
    final recProvider = context.watch<RecurringProvider>();

    final accountSubtitle = authProvider.isCloudUser
        ? '${authProvider.userName} (${l10n.cloudModeSub})'
        : (authProvider.isGuest
            ? '${authProvider.userName} (${l10n.guestModeSub})'
            : '${authProvider.userName} (${l10n.localAccountSub})');

    final isCloudSyncedAccount =
        authProvider.isCloudUser && authProvider.isCloudConfigured;

    final cloudSubtitle = isCloudSyncedAccount
        ? (themeProvider.lastSyncedAt != null
            ? '${l10n.cloudConnected} • ${DateFormatter.formatDateTime(themeProvider.lastSyncedAt!, isArabic: l10n.isArabic)}'
            : l10n.cloudConnected)
        : l10n.cloudSignInPrompt;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settingsTitle),
      ),
      body: ListView(
        children: [
          _SectionHeader(l10n.sectionAccount),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppTheme.primaryColor,
              child: Icon(Icons.person, color: Colors.white, size: 20),
            ),
            title: Text(l10n.profileTitle),
            subtitle: Text(accountSubtitle),
            trailing: const Icon(Icons.navigate_next),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
          const Divider(indent: 72),
          ListTile(
            leading: CircleAvatar(
              backgroundColor:
                  isCloudSyncedAccount ? AppTheme.incomeColor : Colors.blueGrey,
              child: Icon(
                isCloudSyncedAccount
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_upload_outlined,
                color: Colors.white,
                size: 20,
              ),
            ),
            title: Text(l10n.cloudSyncTitle),
            subtitle: Text(cloudSubtitle),
            trailing: isCloudSyncedAccount
                ? TextButton(
                    onPressed: themeProvider.isSyncing
                        ? null
                        : () => _syncNow(context),
                    child: Text(
                      themeProvider.isSyncing ? l10n.syncing : l10n.syncNow,
                    ),
                  )
                : TextButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      );
                    },
                    child: Text(l10n.cloudSignInAction),
                  ),
            onTap: isCloudSyncedAccount
                ? (themeProvider.isSyncing ? null : () => _syncNow(context))
                : () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    );
                  },
          ),
          const Divider(indent: 72),
          ListTile(
            leading: CircleAvatar(
              backgroundColor: themeProvider.hasPinLock
                  ? AppTheme.primaryColor
                  : Colors.blueGrey,
              child: Icon(
                themeProvider.hasPinLock
                    ? Icons.lock_outline_rounded
                    : Icons.lock_open_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            title: Text(l10n.appLockTitle),
            subtitle: Text(
              themeProvider.hasPinLock
                  ? l10n.appLockActiveSub
                  : l10n.appLockOffSub,
            ),
            trailing: Switch(
              value: themeProvider.hasPinLock,
              onChanged: (_) => _togglePinLock(context, themeProvider),
            ),
            onTap: () => _togglePinLock(context, themeProvider),
          ),
          const Divider(indent: 72),

          _SectionHeader(l10n.sectionFinance),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppTheme.primaryColor,
              child: Icon(Icons.savings, color: Colors.white, size: 20),
            ),
            title: Text(l10n.monthlyBudget),
            subtitle: Text(l10n.budgetSub),
            trailing: const Icon(Icons.navigate_next),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BudgetScreen()),
              );
            },
          ),
          const Divider(indent: 72),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFF1565C0),
              child: Icon(Icons.repeat_rounded, color: Colors.white, size: 20),
            ),
            title: Text(l10n.recurringTitle),
            subtitle: Text(
              recProvider.activeRules.isEmpty
                  ? l10n.recurringSub
                  : '${l10n.recurringSub} (${recProvider.activeRules.length})',
            ),
            trailing: const Icon(Icons.navigate_next),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const RecurringScreen()),
              );
            },
          ),
          const Divider(indent: 72),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFF7B1FA2),
              child:
                  Icon(Icons.handshake_outlined, color: Colors.white, size: 20),
            ),
            title: Text(l10n.debtsTitle),
            subtitle: Text(
              debtProvider.activeDebts.isEmpty
                  ? l10n.debtsSub
                  : '${l10n.debtsSub} (${debtProvider.activeDebts.length})',
            ),
            trailing: const Icon(Icons.navigate_next),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DebtsScreen()),
              );
            },
          ),
          const Divider(indent: 72),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppTheme.warningColor,
              child: Icon(Icons.category, color: Colors.white, size: 20),
            ),
            title: Text(l10n.categories),
            subtitle: Text(l10n.categoriesSub),
            trailing: const Icon(Icons.navigate_next),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CategoriesScreen()),
              );
            },
          ),
          const Divider(indent: 72),

          _SectionHeader(l10n.sectionPreferences),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFF1976D2),
              child: Icon(Icons.language, color: Colors.white, size: 20),
            ),
            title: Text(l10n.language),
            subtitle: Text(
              themeProvider.isArabic ? l10n.arabic : l10n.english,
            ),
            trailing: const Icon(Icons.navigate_next),
            onTap: () => _pickLanguage(context, themeProvider),
          ),
          const Divider(indent: 72),
          ListTile(
            leading: CircleAvatar(
              backgroundColor: Colors.indigo,
              child: Icon(
                themeProvider.themeMode == ThemeMode.dark
                    ? Icons.dark_mode
                    : (themeProvider.themeMode == ThemeMode.light
                        ? Icons.light_mode
                        : Icons.brightness_auto),
                color: Colors.white,
                size: 20,
              ),
            ),
            title: Text(l10n.themeTitle),
            subtitle: Text(_themeModeLabel(l10n, themeProvider.themeMode)),
            trailing: const Icon(Icons.navigate_next),
            onTap: () => _pickThemeMode(context, themeProvider),
          ),
          const Divider(indent: 72),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppTheme.incomeColor,
              child:
                  Icon(Icons.currency_exchange, color: Colors.white, size: 20),
            ),
            title: Text(l10n.currencyTitle),
            subtitle: Text(
              '${themeProvider.currency.localizedFullName(l10n.isArabic)} (${themeProvider.currency.localizedSymbol(l10n.isArabic)})',
            ),
            trailing: const Icon(Icons.navigate_next),
            onTap: () => _pickCurrency(context, themeProvider),
          ),
          const Divider(indent: 72),

          _SectionHeader(l10n.sectionAiAndData),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFF00897B),
              child: Icon(Icons.memory_rounded, color: Colors.white, size: 20),
            ),
            title: Text(l10n.aiSettingsTitle),
            subtitle: Text(
              l10n.aiLocalStatusBar(
                context.watch<AiAssistantProvider>().localModelSizeKb,
                context.watch<AiAssistantProvider>().learnedExamplesCount,
              ),
            ),
            trailing: const Icon(Icons.navigate_next),
            onTap: () => _openLocalAiDialog(context),
          ),
          const Divider(indent: 72),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.blueGrey,
              child: Icon(Icons.backup_outlined, color: Colors.white, size: 20),
            ),
            title: Text(l10n.backupTitle),
            subtitle: Text(l10n.backupSub),
            trailing: const Icon(Icons.navigate_next),
            onTap: () => _openBackupSheet(context),
          ),
          const Divider(indent: 72),

          _SectionHeader(l10n.sectionSystem),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppTheme.expenseColor,
              child: Icon(Icons.logout, color: Colors.white, size: 20),
            ),
            title: Text(
              l10n.logout,
              style: const TextStyle(color: AppTheme.expenseColor),
            ),
            subtitle: Text(l10n.logoutSub),
            onTap: () => _confirmLogout(context),
          ),

          const SizedBox(height: 24),
          Center(
            child: Column(
              children: [
                Text(
                  l10n.appName,
                  style: const TextStyle(
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.versionLabel,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                Text(
                  l10n.appTagline,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }

  String _themeModeLabel(AppLocalizations l10n, ThemeMode mode) =>
      switch (mode) {
        ThemeMode.dark => l10n.themeDark,
        ThemeMode.light => l10n.themeLight,
        ThemeMode.system => l10n.themeSystem,
      };

  Future<void> _togglePinLock(
    BuildContext context,
    ThemeProvider themeProvider,
  ) async {
    final l10n = context.l10n;
    final wasEnabled = themeProvider.hasPinLock;
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PinLockScreen(
          mode: wasEnabled ? PinLockMode.disable : PinLockMode.setup,
        ),
      ),
    );
    if (ok == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.incomeColor,
          content: Text(
            wasEnabled ? l10n.pinDisabledMsg : l10n.pinEnabledMsg,
          ),
        ),
      );
    }
  }

  Future<void> _syncNow(BuildContext context) async {
    final l10n = context.l10n;
    final ok = await SessionHelper.syncWithCloud(context);
    if (!context.mounted) return;
    final err = context.read<ThemeProvider>().lastSyncError;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ok ? AppTheme.incomeColor : AppTheme.expenseColor,
        content: Text(
          ok ? l10n.syncedSuccessfully : (err ?? l10n.cloudSignInRequiredToSync),
        ),
      ),
    );
  }

  Future<void> _pickLanguage(
    BuildContext context,
    ThemeProvider provider,
  ) async {
    final l10n = context.l10n;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: RadioGroup<String>(
          groupValue: provider.locale.languageCode,
          onChanged: (code) {
            if (code != null) {
              provider.setLanguageCode(code);
              Navigator.pop(sheetCtx);
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<String>(
                value: 'ar',
                title: Text('${l10n.arabic} (العربية)'),
              ),
              RadioListTile<String>(
                value: 'en',
                title: Text('${l10n.english} (English)'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickThemeMode(
    BuildContext context,
    ThemeProvider provider,
  ) async {
    final l10n = context.l10n;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: RadioGroup<ThemeMode>(
          groupValue: provider.themeMode,
          onChanged: (mode) {
            if (mode != null) {
              provider.setThemeMode(mode);
              Navigator.pop(sheetCtx);
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<ThemeMode>(
                value: ThemeMode.system,
                title: Text(l10n.themeSystem),
              ),
              RadioListTile<ThemeMode>(
                value: ThemeMode.light,
                title: Text(l10n.themeLight),
              ),
              RadioListTile<ThemeMode>(
                value: ThemeMode.dark,
                title: Text(l10n.themeDark),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickCurrency(
    BuildContext context,
    ThemeProvider provider,
  ) async {
    final isArabic = context.l10n.isArabic;
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: AppCurrency.values.map((c) {
            final selected = provider.currency == c;
            return ListTile(
              title: Text(c.localizedFullName(isArabic)),
              subtitle: Text(c.code),
              trailing: Text(
                c.localizedSymbol(isArabic),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: selected ? AppTheme.primaryColor : null,
                ),
              ),
              selected: selected,
              onTap: () {
                provider.setCurrency(c);
                SessionHelper.syncCurrencyPreference(context, c.code);
                Navigator.pop(sheetCtx);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _openLocalAiDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _LocalAiInfoDialog(),
    );
  }

  Future<void> _openBackupSheet(BuildContext context) async {
    final l10n = context.l10n;
    final repo = context.read<AppRepository>();
    final userId = context.read<AuthProvider>().activeUserId;
    final isCloudUser = context.read<AuthProvider>().isCloudUser;
    final currency = context.read<ThemeProvider>().currency;
    final allTxs = context.read<TransactionProvider>().transactions;

    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.table_chart_outlined),
              title: Text(l10n.exportCsvTitle),
              subtitle: Text(l10n.exportCsvSub),
              onTap: () async {
                Navigator.pop(sheetCtx);
                if (allTxs.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.noTransactionsToExport)),
                  );
                  return;
                }
                final csv = CsvExporter.generateTransactionsCsv(
                  allTxs,
                  currency: currency,
                  isArabic: l10n.isArabic,
                );
                final stamp = DateTime.now().toIso8601String().split('T').first;
                final result = await FileExportHelper.saveTextFile(
                  filename: 'rasidy_report_$stamp.csv',
                  content: csv,
                );
                await Clipboard.setData(ClipboardData(text: csv));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: AppTheme.incomeColor,
                    content: Text(
                      result.savedToFile && result.location != null
                          ? l10n.csvExportedTo(result.location!)
                          : l10n.csvCopiedFallback,
                    ),
                  ),
                );
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.copy_all_outlined),
              title: Text(l10n.copyBackupTitle),
              subtitle: Text(l10n.copyBackupSub),
              onTap: () async {
                final json = repo.exportUserBackupJson(userId);
                await Clipboard.setData(ClipboardData(text: json));
                if (!sheetCtx.mounted) return;
                Navigator.pop(sheetCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: AppTheme.incomeColor,
                    content: Text(l10n.backupCopied),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.restore_outlined),
              title: Text(l10n.restoreBackupTitle),
              subtitle: Text(l10n.restoreBackupSub),
              onTap: () async {
                Navigator.pop(sheetCtx);
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                final text = data?.text ?? '';
                if (!context.mounted) return;
                if (text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.clipboardEmpty)),
                  );
                  return;
                }
                final ok = await repo.importUserBackupJson(userId, text);
                if (!context.mounted) return;
                if (ok) {
                  context.read<ThemeProvider>().reload();
                  SessionHelper.loadAllForUser(
                    context,
                    userId,
                    isCloudUser: isCloudUser,
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppTheme.incomeColor,
                      content: Text(l10n.backupRestored),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      backgroundColor: AppTheme.expenseColor,
                      content: Text(l10n.backupInvalid),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.logout),
        content: Text(l10n.logoutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppTheme.expenseColor),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(l10n.logout),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    await SessionHelper.logoutAndClear(context);
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _LocalAiInfoDialog extends StatelessWidget {
  const _LocalAiInfoDialog();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final aiProvider = context.watch<AiAssistantProvider>();

    return AlertDialog(
      title: Text(l10n.aiSettingsTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.memory_rounded,
                    color: AppTheme.primaryColor,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.aiLocalStatusBar(
                        aiProvider.localModelSizeKb,
                        aiProvider.learnedExamplesCount,
                      ),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.aiDialogDesc,
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 12),
            ...l10n.aiLocalCapabilities.map(
              (cap) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 16,
                      color: AppTheme.incomeColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(cap, style: const TextStyle(fontSize: 12.5)),
                    ),
                  ],
                ),
              ),
            ),
            if (aiProvider.learnedExamplesCount > 0) ...[
              const Divider(height: 20),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await aiProvider.resetLocalLearning();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.aiResetMemoryDone)),
                    );
                  },
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: Text(l10n.aiResetMemoryBtn),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.close),
        ),
      ],
    );
  }
}
