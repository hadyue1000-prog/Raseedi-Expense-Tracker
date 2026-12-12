import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../config/api_config.dart';
import '../config/app_theme.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/session_helper.dart';
import '../data/repositories/app_repository.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import 'budget_screen.dart';
import 'categories_screen.dart';
import 'login_screen.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإعدادات'),
      ),
      body: ListView(
        children: [
          const _SectionHeader('الحساب'),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppTheme.primaryColor,
              child: Icon(Icons.person, color: Colors.white, size: 20),
            ),
            title: const Text('الملف الشخصي'),
            subtitle: Text(
              authProvider.isGuest
                  ? '${authProvider.userName} (وضع محلي بدون حساب)'
                  : authProvider.userName,
            ),
            trailing: const Icon(Icons.navigate_next),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileScreen()),
              );
            },
          ),
          const Divider(indent: 72),

          const _SectionHeader('الإدارة المالية'),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppTheme.primaryColor,
              child: Icon(Icons.savings, color: Colors.white, size: 20),
            ),
            title: const Text('الميزانية الشهرية'),
            subtitle: const Text('ضبط الميزانية الكلية وميزانيات التصنيفات'),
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
              backgroundColor: AppTheme.warningColor,
              child: Icon(Icons.category, color: Colors.white, size: 20),
            ),
            title: const Text('التصنيفات'),
            subtitle: const Text('إدارة تصنيفات المصروفات والدخل'),
            trailing: const Icon(Icons.navigate_next),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CategoriesScreen()),
              );
            },
          ),
          const Divider(indent: 72),

          const _SectionHeader('المظهر والتفضيلات'),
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
            title: const Text('مظهر التطبيق'),
            subtitle: Text(_themeModeLabel(themeProvider.themeMode)),
            trailing: const Icon(Icons.navigate_next),
            onTap: () => _pickThemeMode(context, themeProvider),
          ),
          const Divider(indent: 72),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppTheme.incomeColor,
              child: Icon(Icons.currency_exchange, color: Colors.white, size: 20),
            ),
            title: const Text('العملة الافتراضية'),
            subtitle: Text(
              '${themeProvider.currency.fullName} (${themeProvider.currency.symbol})',
            ),
            trailing: const Icon(Icons.navigate_next),
            onTap: () => _pickCurrency(context, themeProvider),
          ),
          const Divider(indent: 72),

          const _SectionHeader('الذكاء الاصطناعي والبيانات'),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFF00897B),
              child: Icon(Icons.auto_awesome, color: Colors.white, size: 20),
            ),
            title: const Text('إعدادات اتصال المساعد الذكي'),
            subtitle: Text(
              ApiConfig.useProxy
                  ? 'متصل عبر خادم وسيط (Proxy)'
                  : (ApiConfig.isApiKeySet
                      ? 'متصل بمفتاح شخصي للتطوير'
                      : 'الوضع المحلي بدون إنترنت'),
            ),
            trailing: const Icon(Icons.navigate_next),
            onTap: () => _openAiSettingsDialog(context),
          ),
          const Divider(indent: 72),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: Colors.blueGrey,
              child: Icon(Icons.backup_outlined, color: Colors.white, size: 20),
            ),
            title: const Text('نسخ احتياطي واستعادة (JSON)'),
            subtitle: const Text('تصدير أو استيراد بياناتك محلياً'),
            trailing: const Icon(Icons.navigate_next),
            onTap: () => _openBackupSheet(context),
          ),
          const Divider(indent: 72),

          const _SectionHeader('النظام'),
          ListTile(
            leading: const CircleAvatar(
              backgroundColor: AppTheme.expenseColor,
              child: Icon(Icons.logout, color: Colors.white, size: 20),
            ),
            title: const Text(
              'تسجيل الخروج',
              style: TextStyle(color: AppTheme.expenseColor),
            ),
            subtitle: const Text('الخروج من الجلسة الحالية مع حفظ بياناتك'),
            onTap: () => _confirmLogout(context),
          ),

          const _SectionHeader('فريق التطوير'),
          const _DeveloperTile(name: 'م. مهند هاني', role: 'مطور التطبيق'),
          const Divider(indent: 72),
          const _DeveloperTile(name: 'م. هادي محمد', role: 'مطور التطبيق'),
          const Divider(indent: 72),
          const _DeveloperTile(name: 'م. محمد عدنان', role: 'مطور التطبيق'),

          const SizedBox(height: 20),
          Center(
            child: Column(
              children: [
                const Text(
                  'رصيدي',
                  style: TextStyle(
                    color: AppTheme.primaryColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'الإصدار 2.0.0',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                Text(
                  'إدارة المصروفات والميزانية بذكاء',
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

  String _themeModeLabel(ThemeMode mode) => switch (mode) {
        ThemeMode.dark => 'الوضع الداكن',
        ThemeMode.light => 'الوضع الفاتح',
        ThemeMode.system => 'تلقائي حسب النظام',
      };

  Future<void> _pickThemeMode(
    BuildContext context,
    ThemeProvider provider,
  ) async {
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
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<ThemeMode>(
                value: ThemeMode.system,
                title: Text('تلقائي حسب النظام'),
              ),
              RadioListTile<ThemeMode>(
                value: ThemeMode.light,
                title: Text('الوضع الفاتح'),
              ),
              RadioListTile<ThemeMode>(
                value: ThemeMode.dark,
                title: Text('الوضع الداكن'),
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
    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: AppCurrency.values.map((c) {
            final selected = provider.currency == c;
            return ListTile(
              title: Text(c.fullName),
              subtitle: Text(c.code),
              trailing: Text(
                c.symbol,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: selected ? AppTheme.primaryColor : null,
                ),
              ),
              selected: selected,
              onTap: () {
                provider.setCurrency(c);
                Navigator.pop(sheetCtx);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _openAiSettingsDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _AiCredentialsDialog(),
    );
  }

  Future<void> _openBackupSheet(BuildContext context) async {
    final repo = context.read<AppRepository>();
    final userId = context.read<AuthProvider>().activeUserId;

    await showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_all_outlined),
              title: const Text('نسخ نسخة احتياطية (JSON)'),
              subtitle: const Text('تُنسخ بياناتك إلى الحافظة لحفظها بأمان'),
              onTap: () async {
                final json = repo.exportUserBackupJson(userId);
                await Clipboard.setData(ClipboardData(text: json));
                if (!sheetCtx.mounted) return;
                Navigator.pop(sheetCtx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: AppTheme.incomeColor,
                    content: Text('تم نسخ النسخة الاحتياطية إلى الحافظة'),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.restore_outlined),
              title: const Text('استعادة من الحافظة (JSON)'),
              subtitle: const Text('استيراد نسخة احتياطية محفوظة مسبقاً'),
              onTap: () async {
                Navigator.pop(sheetCtx);
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                final text = data?.text ?? '';
                if (!context.mounted) return;
                if (text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('الحافظة فارغة')),
                  );
                  return;
                }
                final ok = await repo.importUserBackupJson(userId, text);
                if (!context.mounted) return;
                if (ok) {
                  context.read<ThemeProvider>().reload();
                  SessionHelper.loadAllForUser(context, userId);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: AppTheme.incomeColor,
                      content: Text('تم استعادة النسخة الاحتياطية بنجاح'),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: AppTheme.expenseColor,
                      content: Text('ملف النسخة الاحتياطية غير صالح'),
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل أنت متأكد من تسجيل الخروج من الجلسة الحالية؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppTheme.expenseColor),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('تسجيل الخروج'),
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

class _DeveloperTile extends StatelessWidget {
  final String name;
  final String role;

  const _DeveloperTile({required this.name, required this.role});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.14),
        child: const Icon(Icons.person, color: AppTheme.primaryColor, size: 20),
      ),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(role),
    );
  }
}

class _AiCredentialsDialog extends StatefulWidget {
  const _AiCredentialsDialog();

  @override
  State<_AiCredentialsDialog> createState() => _AiCredentialsDialogState();
}

class _AiCredentialsDialogState extends State<_AiCredentialsDialog> {
  final _proxyController = TextEditingController();
  final _apiKeyController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final theme = context.read<ThemeProvider>();
    _proxyController.text = theme.runtimeProxyUrl;
    _apiKeyController.text = theme.runtimeApiKey;
  }

  @override
  void dispose() {
    _proxyController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('إعدادات المساعد الذكي'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'للإنتاج، يُنصح بوضع رابط خادم وسيط (Proxy URL). للتجربة الشخصية المحلية يمكنك إدخال مفتاح Gemini هنا (يُحفظ على جهازك فقط).',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _proxyController,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(
                labelText: 'رابط الخادم الوسيط (اختياري)',
                hintText: 'https://your-proxy.workers.dev',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _apiKeyController,
              obscureText: true,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(
                labelText: 'مفتاح Gemini API (للتطوير الشخصي)',
                hintText: 'AIza...',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () async {
            await context.read<ThemeProvider>().saveAiSettings(
                  apiKey: _apiKeyController.text,
                  proxyUrl: _proxyController.text,
                );
            if (!context.mounted) return;
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                backgroundColor: AppTheme.incomeColor,
                content: Text('تم حفظ إعدادات الذكاء الاصطناعي'),
              ),
            );
          },
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
