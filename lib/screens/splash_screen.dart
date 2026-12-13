import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/session_helper.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import 'login_screen.dart';
import 'main_shell_screen.dart';
import 'onboarding_screen.dart';
import 'pin_lock_screen.dart';

class SplashScreen extends StatefulWidget {
  final Duration duration;

  const SplashScreen({
    super.key,
    this.duration = const Duration(milliseconds: 1400),
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, _navigateNext);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _navigateNext() {
    if (!mounted) return;

    final themeProvider = context.read<ThemeProvider>();
    final authProvider = context.read<AuthProvider>();

    Widget destination;
    if (!themeProvider.onboardingSeen) {
      destination = const OnboardingScreen();
    } else if (authProvider.isLoggedIn) {
      SessionHelper.loadAllForUser(
        context,
        authProvider.activeUserId,
        isCloudUser: authProvider.isCloudUser,
      );
      if (themeProvider.hasPinLock) {
        destination = PinLockScreen(
          mode: PinLockMode.verify,
          onUnlocked: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (_) => const MainShellScreen()),
            );
          },
        );
      } else {
        destination = const MainShellScreen();
      }
    } else {
      destination = const LoginScreen();
    }

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => destination),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: AppTheme.primaryColor,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 156,
                height: 156,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Image.asset(
                  'icon/logo.png',
                  fit: BoxFit.contain,
                  cacheWidth: 320,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                l10n.appName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 38,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                l10n.appTagline,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 36),
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
