import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/session_helper.dart';
import '../core/utils/validators.dart';
import '../providers/auth_provider.dart';
import '../widgets/custom_button.dart';
import '../widgets/custom_text_field.dart';
import 'main_shell_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String _selectedRole = AppLocalizations.roleKeys.first;
  bool _submitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final l10n = context.l10n;
    setState(() => _submitting = true);
    final auth = context.read<AuthProvider>();
    final result = await auth.register(
      name: _nameController.text,
      email: _emailController.text,
      password: _passwordController.text,
      role: _selectedRole,
      isArabic: l10n.isArabic,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (!result.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.expenseColor,
          content: Text(
            result.errorMessage ??
                (l10n.isArabic ? 'تعذّر إنشاء الحساب' : 'Registration failed'),
          ),
        ),
      );
      return;
    }

    if (result.requiresEmailConfirmation) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.incomeColor,
          content: Text(
            l10n.isArabic
                ? 'تم إنشاء الحساب! تحقق من بريدك الإلكتروني لتأكيده ثم سجّل الدخول.'
                : 'Account created! Please confirm your email, then sign in.',
          ),
        ),
      );
      Navigator.pop(context);
      return;
    }

    if (auth.hasGuestDataToMigrate && mounted) {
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
        await auth.migrateGuestDataToCurrentUser();
      }
    }

    if (!mounted) return;
    SessionHelper.loadAllForUser(
      context,
      auth.activeUserId,
      isCloudUser: auth.isCloudUser,
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppTheme.incomeColor,
        content: Text(l10n.accountCreatedSuccess),
      ),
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
    final auth = context.watch<AuthProvider>();
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.createAccountTitle),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.createAccountHeader,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  auth.isCloudConfigured
                      ? l10n.createAccountCloudHint
                      : l10n.createAccountLocalHint,
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                CustomTextField(
                  label: l10n.fullName,
                  controller: _nameController,
                  hint: l10n.isArabic ? 'مثال: أحمد محمد' : 'e.g. Ahmed Ali',
                  prefixIcon: Icons.person_outline,
                  textInputAction: TextInputAction.next,
                  validator: (v) =>
                      AppValidators.validateName(v, isArabic: l10n.isArabic),
                ),
                const SizedBox(height: 16),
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
                Text(
                  l10n.role,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: _selectedRole,
                  items: AppLocalizations.roleKeys
                      .map(
                        (r) => DropdownMenuItem(
                          value: r,
                          child: Text(l10n.localizeRole(r)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _selectedRole = value);
                  },
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  label: l10n.password,
                  controller: _passwordController,
                  hint: l10n.isArabic ? '6 أحرف على الأقل' : 'At least 6 chars',
                  prefixIcon: Icons.lock_outline,
                  obscureText: true,
                  textInputAction: TextInputAction.next,
                  validator: (v) => AppValidators.validatePassword(
                    v,
                    isArabic: l10n.isArabic,
                  ),
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  label: l10n.confirmPassword,
                  controller: _confirmPasswordController,
                  hint: l10n.isArabic
                      ? 'أعد إدخال كلمة المرور'
                      : 'Re-enter your password',
                  prefixIcon: Icons.lock_outline,
                  obscureText: true,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _register(),
                  validator: (val) {
                    if (val == null || val.isEmpty) {
                      return l10n.isArabic
                          ? 'يرجى تأكيد كلمة المرور'
                          : 'Please confirm your password';
                    }
                    if (val != _passwordController.text) {
                      return l10n.isArabic
                          ? 'كلمتا المرور غير متطابقتين'
                          : 'Passwords do not match';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 28),
                CustomButton(
                  text: l10n.createAccountAndContinue,
                  isLoading: _submitting,
                  onPressed: _register,
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${l10n.alreadyHaveAccount} '),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        l10n.login,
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
