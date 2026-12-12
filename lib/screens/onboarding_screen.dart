import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/session_helper.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../widgets/custom_button.dart';
import 'login_screen.dart';
import 'main_shell_screen.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  Future<void> _startDirectly(BuildContext context) async {
    final theme = context.read<ThemeProvider>();
    final auth = context.read<AuthProvider>();
    await theme.markOnboardingSeen();
    await auth.continueAsGuest(
      name: theme.isArabic ? 'مستخدم رصيدي' : 'Rasidy User',
    );
    if (!context.mounted) return;
    SessionHelper.loadAllForUser(
      context,
      auth.activeUserId,
      isCloudUser: false,
    );
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainShellScreen()),
    );
  }

  Future<void> _goToLogin(BuildContext context) async {
    await context.read<ThemeProvider>().markOnboardingSeen();
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeProvider = context.watch<ThemeProvider>();
    final l10n = context.l10n;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 48,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: ActionChip(
                        avatar: const Icon(Icons.language, size: 18),
                        label: Text(
                          themeProvider.isArabic ? 'English' : 'العربية',
                        ),
                        onPressed: themeProvider.toggleLanguage,
                      ),
                    ),
                    Column(
                      children: [
                        Container(
                          width: 140,
                          height: 140,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Image.asset(
                            'icon/logo.png',
                            fit: BoxFit.contain,
                            cacheWidth: 280,
                          ),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          l10n.welcomeTitle,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.welcomeDesc,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 28),
                        _FeatureRow(
                          icon: Icons.add_circle_outline,
                          text: l10n.feature1,
                        ),
                        const SizedBox(height: 12),
                        _FeatureRow(
                          icon: Icons.pie_chart_outline,
                          text: l10n.feature2,
                        ),
                        const SizedBox(height: 12),
                        _FeatureRow(
                          icon: Icons.cloud_sync_outlined,
                          text: l10n.feature3,
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Column(
                      children: [
                        CustomButton(
                          text: l10n.startDirectly,
                          icon: Icons.rocket_launch_outlined,
                          onPressed: () => _startDirectly(context),
                        ),
                        const SizedBox(height: 12),
                        CustomButton(
                          text: l10n.loginOrRegister,
                          outlined: true,
                          onPressed: () => _goToLogin(context),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FeatureRow({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
