import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/validators.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/custom_text_field.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _editProfile(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const _EditProfileDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final tx = context.watch<TransactionProvider>();
    final currency = context.watch<ThemeProvider>().currency;

    // استخدام characters.first لحماية الأسماء التي تبدأ بإيموجي
    final initial = auth.userName.trim().isNotEmpty
        ? auth.userName.trim().characters.first.toUpperCase()
        : 'م';

    final headerBg =
        theme.appBarTheme.backgroundColor ?? theme.colorScheme.primary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('الملف الشخصي'),
        actions: [
          IconButton(
            tooltip: 'تعديل الملف الشخصي',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _editProfile(context),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
              decoration: BoxDecoration(
                color: headerBg,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(28),
                ),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: Colors.white,
                    child: Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    auth.userName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    auth.isGuest
                        ? 'وضع محلي (بدون حساب)'
                        : auth.userEmail,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'ملخص النشاط الإجمالي',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _ActivityBox(
                          label: 'العمليات',
                          value: '${tx.transactions.length}',
                          icon: Icons.receipt_outlined,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActivityBox(
                          label: 'الرصيد',
                          value: CurrencyFormatter.format(
                            tx.getBalance(),
                            currency,
                          ),
                          icon: Icons.account_balance_wallet_outlined,
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ActivityBox(
                          label: 'المصروفات',
                          value: CurrencyFormatter.format(
                            tx.getTotalExpense(),
                            currency,
                          ),
                          icon: Icons.arrow_upward,
                          color: AppTheme.expenseColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'بيانات الحساب',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(
                            Icons.person_outline,
                            color: AppTheme.primaryColor,
                          ),
                          title: const Text('الاسم'),
                          subtitle: Text(auth.userName),
                        ),
                        const Divider(height: 1),
                        if (!auth.isGuest) ...[
                          ListTile(
                            leading: const Icon(
                              Icons.email_outlined,
                              color: AppTheme.primaryColor,
                            ),
                            title: const Text('البريد الإلكتروني'),
                            subtitle: Text(auth.userEmail),
                          ),
                          const Divider(height: 1),
                        ],
                        ListTile(
                          leading: const Icon(
                            Icons.badge_outlined,
                            color: AppTheme.primaryColor,
                          ),
                          title: const Text('الصفة'),
                          subtitle: Text(auth.userRole),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityBox extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _ActivityBox({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: TextStyle(color: color, fontSize: 11)),
        ],
      ),
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog();

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  late String _selectedRole;

  static const List<String> _roles = [
    'طالب جامعي',
    'موظف',
    'عمل حر',
    'أخرى',
  ];

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _nameController.text = auth.userName;
    _selectedRole =
        _roles.contains(auth.userRole) ? auth.userRole : _roles.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تعديل الملف الشخصي'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomTextField(
              label: 'الاسم',
              controller: _nameController,
              validator: AppValidators.validateName,
            ),
            const SizedBox(height: 14),
            const Text(
              'الصفة',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: _selectedRole,
              items: _roles
                  .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedRole = v);
              },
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
            if (!(_formKey.currentState?.validate() ?? false)) return;
            await context.read<AuthProvider>().updateProfile(
                  name: _nameController.text,
                  role: _selectedRole,
                );
            if (!context.mounted) return;
            Navigator.pop(context);
          },
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}
