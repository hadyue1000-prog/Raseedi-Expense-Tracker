import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/currency_formatter.dart';
import '../models/category_model.dart';
import '../models/transaction_model.dart';
import '../providers/category_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  TransactionType get _activeType =>
      _tabController.index == 0
          ? TransactionType.expense
          : TransactionType.income;

  Future<void> _openCategoryDialog({CategoryModel? existing}) async {
    final type = existing?.type ?? _activeType;
    await showDialog<void>(
      context: context,
      builder: (_) => _CategoryFormDialog(type: type, existing: existing),
    );
  }

  Future<void> _confirmDelete(CategoryModel category) async {
    final l10n = context.l10n;
    final displayName = l10n.localizeCategoryName(category.name);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.deleteCategoryTitle),
        content: Text(l10n.deleteCategoryBody(displayName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppTheme.expenseColor),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final catProvider = context.read<CategoryProvider>();
    final txProvider = context.read<TransactionProvider>();
    final deleted = await catProvider.deleteCategory(category.id);
    if (deleted) {
      await txProvider.reassignCategory(category.name, 'أخرى');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.deletedCategoryMsg(displayName))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final categoryProvider = context.watch<CategoryProvider>();
    final transProvider = context.watch<TransactionProvider>();
    final currency = context.watch<ThemeProvider>().currency;
    final expenseTotals = transProvider.getExpenseByCategory();
    final incomeTotals = transProvider.getIncomeByCategory();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.manageCategories),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: [
            Tab(
              text:
                  '${l10n.expenses} (${categoryProvider.expenseCategories.length})',
            ),
            Tab(
              text:
                  '${l10n.income} (${categoryProvider.incomeCategories.length})',
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCategoryDialog(),
        icon: const Icon(Icons.add),
        label: Text(l10n.newCategory),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildGrid(
            categories: categoryProvider.expenseCategories,
            totalsMap: expenseTotals,
            currency: currency,
          ),
          _buildGrid(
            categories: categoryProvider.incomeCategories,
            totalsMap: incomeTotals,
            currency: currency,
          ),
        ],
      ),
    );
  }

  Widget _buildGrid({
    required List<CategoryModel> categories,
    required Map<String, double> totalsMap,
    required AppCurrency currency,
  }) {
    final l10n = context.l10n;
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisExtent: 158,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: categories.length,
      itemBuilder: (context, index) {
        final cat = categories[index];
        final spent = totalsMap[cat.name] ?? 0;

        return Material(
          color: cat.color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap:
                cat.isCustom ? () => _openCategoryDialog(existing: cat) : null,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cat.color.withValues(alpha: 0.3)),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(cat.icon, color: cat.color, size: 32),
                          const SizedBox(height: 8),
                          Text(
                            l10n.localizeCategoryName(cat.name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: cat.color,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            l10n.localizeCategoryDescription(cat.description),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                          if (spent > 0) ...[
                            const SizedBox(height: 4),
                            Text(
                              CurrencyFormatter.format(
                                spent,
                                currency,
                                isArabic: l10n.isArabic,
                              ),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: cat.color,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (cat.isCustom)
                    PositionedDirectional(
                      top: 2,
                      end: 2,
                      child: IconButton(
                        tooltip: l10n.delete,
                        icon: const Icon(
                          Icons.close,
                          size: 18,
                          color: AppTheme.expenseColor,
                        ),
                        onPressed: () => _confirmDelete(cat),
                      ),
                    ),
                  if (cat.isCustom)
                    PositionedDirectional(
                      top: 8,
                      start: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: cat.color.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          l10n.customBadge,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CategoryFormDialog extends StatefulWidget {
  final TransactionType type;
  final CategoryModel? existing;

  const _CategoryFormDialog({
    required this.type,
    this.existing,
  });

  @override
  State<_CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<_CategoryFormDialog> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();

  late Color _selectedColor;
  late String _selectedIconKey;
  String? _errorText;

  static const List<Color> _palette = [
    Color(0xFFD94A4A),
    Color(0xFFE91E63),
    Color(0xFF9C27B0),
    Color(0xFF3F51B5),
    Color(0xFF2196F3),
    Color(0xFF2F8F83),
    Color(0xFF2E9B5F),
    Color(0xFFFF9800),
    Color(0xFF795548),
    Color(0xFF607D8B),
  ];

  static const List<String> _iconKeys = [
    'shopping_bag',
    'coffee',
    'restaurant',
    'directions_bus',
    'school',
    'sports_esports',
    'local_hospital',
    'fitness_center',
    'movie',
    'flight',
    'pets',
    'celebration',
    'build',
    'work',
    'card_giftcard',
    'phone_android',
    'attach_money',
    'star',
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    if (existing != null) {
      _nameController.text = existing.name;
      _descController.text = existing.description;
      _selectedColor = existing.color;
      _selectedIconKey = existing.iconKey;
    } else {
      _selectedColor = _palette[5];
      _selectedIconKey = _iconKeys.first;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final provider = context.read<CategoryProvider>();
    final txProvider = context.read<TransactionProvider>();
    String? error;

    if (widget.existing != null) {
      final oldName = widget.existing!.name;
      final updated = widget.existing!.copyWith(
        name: _nameController.text.trim(),
        description: _descController.text.trim().isEmpty
            ? 'تصنيف مخصص'
            : _descController.text.trim(),
        iconKey: _selectedIconKey,
        colorValue: _selectedColor.toARGB32(),
      );
      error = await provider.updateCategory(updated);
      if (error == null && oldName != updated.name) {
        await txProvider.reassignCategory(oldName, updated.name);
      }
    } else {
      error = await provider.addCategory(
        name: _nameController.text,
        description: _descController.text,
        iconKey: _selectedIconKey,
        colorValue: _selectedColor.toARGB32(),
        type: widget.type,
      );
    }

    if (!mounted) return;
    if (error != null) {
      setState(() => _errorText = error);
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isEdit = widget.existing != null;
    return AlertDialog(
      title: Text(isEdit ? l10n.editCategoryTitle : l10n.addCategoryTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: l10n.categoryName,
                hintText: l10n.categoryNameHint,
                errorText: _errorText,
              ),
              onChanged: (_) => setState(() => _errorText = null),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descController,
              decoration: InputDecoration(
                labelText: l10n.descriptionOptional,
                hintText: l10n.descriptionHint,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.chooseColor,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _palette.map((color) {
                final selected = _selectedColor.toARGB32() == color.toARGB32();
                return InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => setState(() => _selectedColor = color),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(color: Colors.white, width: 2.5)
                          : null,
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: color.withValues(alpha: 0.6),
                                blurRadius: 6,
                              ),
                            ]
                          : null,
                    ),
                    child: selected
                        ? const Icon(Icons.check, color: Colors.white, size: 16)
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.chooseIcon,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _iconKeys.map((key) {
                final selected = _selectedIconKey == key;
                final iconData = CategoryIcons.resolve(key);
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _selectedIconKey = key),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: selected
                          ? _selectedColor.withValues(alpha: 0.18)
                          : Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(10),
                      border: selected
                          ? Border.all(color: _selectedColor, width: 2)
                          : null,
                    ),
                    child: Icon(
                      iconData,
                      size: 20,
                      color: selected
                          ? _selectedColor
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(isEdit ? l10n.save : l10n.add),
        ),
      ],
    );
  }
}
