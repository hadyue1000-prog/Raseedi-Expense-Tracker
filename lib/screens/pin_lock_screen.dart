import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../providers/theme_provider.dart';

enum PinLockMode { verify, setup, disable }

/// شاشة قفل التطبيق برقم سري (4 أرقام) تعمل بسلاسة على Android وWindows وWeb.
class PinLockScreen extends StatefulWidget {
  final PinLockMode mode;
  final VoidCallback? onUnlocked;

  const PinLockScreen({
    super.key,
    required this.mode,
    this.onUnlocked,
  });

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  static const int _pinLength = 4;

  String _entered = '';
  String? _firstSetupPin;
  String? _error;

  void _appendDigit(String digit) {
    if (_entered.length >= _pinLength) return;
    setState(() {
      _error = null;
      _entered += digit;
    });
    if (_entered.length == _pinLength) {
      _handleComplete();
    }
  }

  void _backspace() {
    if (_entered.isEmpty) return;
    setState(() {
      _error = null;
      _entered = _entered.substring(0, _entered.length - 1);
    });
  }

  Future<void> _handleComplete() async {
    final l10n = context.l10n;
    final themeProvider = context.read<ThemeProvider>();

    switch (widget.mode) {
      case PinLockMode.verify:
        if (themeProvider.verifyPin(_entered)) {
          if (widget.onUnlocked != null) {
            widget.onUnlocked!();
          } else if (Navigator.canPop(context)) {
            Navigator.pop(context, true);
          }
        } else {
          setState(() {
            _entered = '';
            _error = l10n.pinWrongError;
          });
        }
      case PinLockMode.setup:
        if (_firstSetupPin == null) {
          setState(() {
            _firstSetupPin = _entered;
            _entered = '';
          });
        } else if (_firstSetupPin == _entered) {
          await themeProvider.setPinLock(_entered);
          if (!mounted) return;
          if (Navigator.canPop(context)) {
            Navigator.pop(context, true);
          }
        } else {
          setState(() {
            _firstSetupPin = null;
            _entered = '';
            _error = l10n.pinMismatchError;
          });
        }
      case PinLockMode.disable:
        if (themeProvider.verifyPin(_entered)) {
          await themeProvider.clearPinLock();
          if (!mounted) return;
          if (Navigator.canPop(context)) {
            Navigator.pop(context, true);
          }
        } else {
          setState(() {
            _entered = '';
            _error = l10n.pinWrongError;
          });
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final canClose = widget.mode != PinLockMode.verify;

    final title = switch (widget.mode) {
      PinLockMode.verify => l10n.enterPinTitle,
      PinLockMode.setup =>
        _firstSetupPin == null ? l10n.createPinTitle : l10n.confirmPinTitle,
      PinLockMode.disable => l10n.disablePinTitle,
    };

    return PopScope(
      canPop: canClose,
      child: Scaffold(
        appBar: canClose ? AppBar(title: Text(l10n.appLockTitle)) : null,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircleAvatar(
                      radius: 30,
                      backgroundColor: AppTheme.primaryColor,
                      child: Icon(
                        Icons.lock_outline_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(_pinLength, (idx) {
                          final filled = idx < _entered.length;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            margin: const EdgeInsets.symmetric(horizontal: 10),
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: filled
                                  ? AppTheme.primaryColor
                                  : Colors.transparent,
                              border: Border.all(
                                color: _error != null
                                    ? AppTheme.expenseColor
                                    : AppTheme.primaryColor,
                                width: 2,
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 20,
                      child: _error != null
                          ? Text(
                              _error!,
                              style: const TextStyle(
                                color: AppTheme.expenseColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : null,
                    ),
                    const SizedBox(height: 14),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Column(
                        children: [
                          _buildRow(['1', '2', '3']),
                          const SizedBox(height: 10),
                          _buildRow(['4', '5', '6']),
                          const SizedBox(height: 10),
                          _buildRow(['7', '8', '9']),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              const SizedBox(width: 62, height: 62),
                              _digitButton('0'),
                              SizedBox(
                                width: 62,
                                height: 62,
                                child: IconButton(
                                  onPressed: _backspace,
                                  icon: const Icon(Icons.backspace_outlined),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map(_digitButton).toList(),
    );
  }

  Widget _digitButton(String digit) {
    return SizedBox(
      width: 62,
      height: 62,
      child: OutlinedButton(
        onPressed: () => _appendDigit(digit),
        style: OutlinedButton.styleFrom(
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
        ),
        child: Text(
          digit,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
