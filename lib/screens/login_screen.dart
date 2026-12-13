import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/session_helper.dart';
import '../core/utils/validators.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import 'main_shell_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final isArabic = context.l10n.isArabic;
    setState(() => _submitting = true);
    final auth = context.read<AuthProvider>();
    final result = await auth.login(
      _emailController.text,
      _passwordController.text,
      isArabic: isArabic,
    );
    if (!mounted) return;
    setState(() => _submitting = false);

    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.expenseColor,
          content: Text(
            result.errorMessage ??
                (isArabic ? 'تعذّر تسجيل الدخول' : 'Sign in failed'),
          ),
        ),
      );
      return;
    }

    if (auth.hasGuestDataToMigrate && mounted) {
      await _promptGuestMigration(auth);
    }

    if (!mounted) return;
    SessionHelper.loadAllForUser(
      context,
      auth.activeUserId,
      isCloudUser: auth.isCloudUser,
    );
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainShellScreen()),
      (_) => false,
    );
  }

  Future<void> _promptGuestMigration(AuthProvider auth) async {
    final l10n = context.l10n;
    final migrate = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.migrateGuestTitle),
        content: Text(l10n.migrateGuestBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(l10n.skipMigration),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(l10n.migrateNow),
          ),
        ],
      ),
    );
    if (migrate == true && mounted) {
      final count = await auth.migrateGuestDataToCurrentUser();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.incomeColor,
          content: Text(l10n.migratedSuccess(count)),
        ),
      );
    }
  }

  Future<void> _openForgotPasswordDialog() async {
    final l10n = context.l10n;
    final ctrl = TextEditingController(text: _emailController.text.trim());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.forgotPassword),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.forgotPasswordDesc, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: l10n.email,
                hintText: 'example@email.com',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(l10n.sendResetLink),
          ),
        ],
      ),
    );

    final email = ctrl.text.trim();
    ctrl.dispose();
    if (confirmed != true || !mounted) return;

    final res = await context
        .read<AuthProvider>()
        .sendPasswordResetEmail(email, isArabic: l10n.isArabic);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            res.success ? AppTheme.incomeColor : AppTheme.expenseColor,
        content: Text(
          res.success ? l10n.resetLinkSent : (res.errorMessage ?? ''),
        ),
      ),
    );
  }

  Future<void> _continueAsGuest() async {
    final theme = context.read<ThemeProvider>();
    final auth = context.read<AuthProvider>();
    await auth.continueAsGuest(
      name: theme.isArabic ? 'مستخدم رصيدي' : 'Rasidy User',
    );
    if (!mounted) return;
    SessionHelper.loadAllForUser(
      context,
      auth.activeUserId,
      isCloudUser: false,
    );
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainShellScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeProvider = context.watch<ThemeProvider>();
    final auth = context.watch<AuthProvider>();
    final l10n = context.l10n;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: ActionChip(
                    avatar: const Icon(Icons.language, size: 18),
                    label: Text(themeProvider.isArabic ? 'English' : 'العربية'),
                    onPressed: themeProvider.toggleLanguage,
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Image.asset(
                    'icon/logo.png',
                    width: 84,
                    cacheWidth: 168,
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    l10n.appName,
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: (auth.isCloudConfigured
                              ? AppTheme.incomeColor
                              : theme.colorScheme.primary)
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          auth.isCloudConfigured
                              ? Icons.cloud_done_outlined
                              : Icons.phone_android_outlined,
                          size: 16,
                          color: auth.isCloudConfigured
                              ? AppTheme.incomeColor
                              : theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            auth.isCloudConfigured
                                ? l10n.cloudAuthActive
                                : l10n.localAuthMode,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: auth.isCloudConfigured
                                  ? AppTheme.incomeColor
                                  : theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  l10n.login,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.loginSubtitle,
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 22),
                CustomTextField(
                  label: l10n.email,
                  controller: _emailController,
                  hint: 'example@email.com',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  textDirection: TextDirection.ltr,
                  textInputAction: TextInputAction.next,
                  validator: (v) =>
                      AppValidators.validateEmail(v, isArabic: l10n.isArabic),
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  label: l10n.password,
                  controller: _passwordController,
                  hint: '••••••••',
                  prefixIcon: Icons.lock_outline,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _login(),
                  validator: (v) => AppValidators.validatePassword(
                    v,
                    isArabic: l10n.isArabic,
                  ),
                ),
                if (auth.isCloudConfigured)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: _openForgotPasswordDialog,
                      child: Text(l10n.forgotPassword),
                    ),
                  )
                else
                  const SizedBox(height: 16),
                const SizedBox(height: 8),
                CustomButton(
                  text: l10n.login,
                  isLoading: _submitting,
                  onPressed: _login,
                ),
                const SizedBox(height: 12),
                CustomButton(
                  text: l10n.continueAsGuest,
                  outlined: true,
                  icon: Icons.person_outline,
                  onPressed: _continueAsGuest,
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${l10n.noAccount} '),
                    TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RegisterScreen(),
                          ),
                        );
                      },
                      child: Text(
                        l10n.createNewAccount,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
