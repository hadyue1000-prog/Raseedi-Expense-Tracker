import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../core/utils/date_formatter.dart';
import '../models/transaction_model.dart';
import '../providers/category_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/empty_state_widget.dart';
import '../widgets/month_selector_bar.dart';
import '../widgets/transaction_details_sheet.dart';
import '../widgets/transaction_tile.dart';
import 'add_edit_transaction_screen.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchController.text = context.read<TransactionProvider>().searchQuery;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final transProvider = context.watch<TransactionProvider>();
    final categoryProvider = context.watch<CategoryProvider>();

    final filtered = transProvider.filteredTransactions;
    final hasActiveFilters = transProvider.searchQuery.isNotEmpty ||
        transProvider.typeFilter != null ||
        transProvider.categoryFilter != null;

    // تجميع العمليات حسب اليوم
    final grouped = <String, List<TransactionModel>>{};
    for (final tx in filtered) {
      final header = DateFormatter.formatDayGroupHeader(tx.date);
      grouped.putIfAbsent(header, () => []).add(tx);
    }

    final allCategoryNames = {
      ...categoryProvider.expenseCategories.map((c) => c.name),
      ...categoryProvider.incomeCategories.map((c) => c.name),
    }.toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('العمليات المالية'),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () {
              transProvider.setFilterBySelectedMonth(
                !transProvider.filterBySelectedMonth,
              );
            },
            icon: Icon(
              transProvider.filterBySelectedMonth
                  ? Icons.calendar_month
                  : Icons.all_inclusive,
              size: 18,
            ),
            label: Text(
              transProvider.filterBySelectedMonth ? 'شهري' : 'الكل',
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const AddEditTransactionScreen(),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('عملية جديدة'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                if (transProvider.filterBySelectedMonth) ...[
                  MonthSelectorBar(
                    selectedMonth: transProvider.selectedMonth,
                    onPrevious: transProvider.previousMonth,
                    onNext: transProvider.nextMonth,
                    onResetToCurrent: () =>
                        transProvider.setSelectedMonth(DateTime.now()),
                  ),
                  const SizedBox(height: 10),
                ],

                // -------- شريط البحث --------
                TextField(
                  controller: _searchController,
                  onChanged: transProvider.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'ابحث بالعنوان أو التصنيف أو الملاحظة...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: transProvider.searchQuery.isNotEmpty
                        ? IconButton(
                            tooltip: 'مسح البحث',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _searchController.clear();
                              transProvider.setSearchQuery('');
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),

                // -------- فلاتر النوع والتصنيف --------
                SizedBox(
                  height: 38,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _FilterChipItem(
                        label: 'الكل',
                        selected: transProvider.typeFilter == null,
                        onSelected: () => transProvider.setTypeFilter(null),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipItem(
                        label: 'مصروفات',
                        selected:
                            transProvider.typeFilter == TransactionType.expense,
                        color: AppTheme.expenseColor,
                        onSelected: () => transProvider
                            .setTypeFilter(TransactionType.expense),
                      ),
                      const SizedBox(width: 8),
                      _FilterChipItem(
                        label: 'دخل',
                        selected:
                            transProvider.typeFilter == TransactionType.income,
                        color: AppTheme.incomeColor,
                        onSelected: () =>
                            transProvider.setTypeFilter(TransactionType.income),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: const Icon(Icons.filter_list, size: 16),
                        label: Text(
                          transProvider.categoryFilter ?? 'كل التصنيفات',
                        ),
                        onPressed: () => _pickCategoryFilter(
                          context,
                          allCategoryNames,
                          transProvider,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // -------- القائمة المجمّعة باليوم --------
          Expanded(
            child: filtered.isEmpty
                ? EmptyStateWidget(
                    icon: hasActiveFilters
                        ? Icons.search_off_outlined
                        : Icons.receipt_long_outlined,
                    title: hasActiveFilters
                        ? 'لا توجد عمليات تطابق الفلتر الحالي'
                        : 'لا توجد عمليات مسجلة',
                    subtitle: hasActiveFilters
                        ? 'جرّب تغيير كلمة البحث أو مسح الفلاتر.'
                        : 'اضغط على «عملية جديدة» للبدء في تسجيل مصروفاتك.',
                    actionLabel: hasActiveFilters ? 'مسح الفلاتر' : null,
                    onAction: hasActiveFilters
                        ? () {
                            _searchController.clear();
                            transProvider.clearFilters();
                          }
                        : null,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                    itemCount: grouped.length,
                    itemBuilder: (context, groupIndex) {
                      final entry = grouped.entries.elementAt(groupIndex);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 4,
                            ),
                            child: Text(
                              entry.key,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ),
                          ...entry.value.map((tx) {
                            return Dismissible(
                              key: ValueKey(tx.id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 20),
                                alignment: AlignmentDirectional.centerEnd,
                                decoration: BoxDecoration(
                                  color: AppTheme.expenseColor,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.delete_outline,
                                  color: Colors.white,
                                ),
                              ),
                              onDismissed: (_) {
                                TransactionDetailsSheet.deleteWithUndo(
                                  context,
                                  tx,
                                );
                              },
                              child: TransactionTile(
                                transaction: tx,
                                showDate: false,
                                onTap: () =>
                                    TransactionDetailsSheet.show(context, tx),
                                onLongPress: () =>
                                    TransactionDetailsSheet.confirmAndDelete(
                                  context,
                                  tx,
                                ),
                              ),
                            );
                          }),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickCategoryFilter(
    BuildContext context,
    List<String> categories,
    TransactionProvider provider,
  ) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.all_inclusive),
              title: const Text('كل التصنيفات'),
              selected: provider.categoryFilter == null,
              onTap: () => Navigator.pop(sheetCtx, '__ALL__'),
            ),
            const Divider(height: 1),
            ...categories.map(
              (cat) => ListTile(
                title: Text(cat),
                selected: provider.categoryFilter == cat,
                onTap: () => Navigator.pop(sheetCtx, cat),
              ),
            ),
          ],
        ),
      ),
    );

    if (chosen == null) return;
    provider.setCategoryFilter(chosen == '__ALL__' ? null : chosen);
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool selected;
  final Color? color;
  final VoidCallback onSelected;

  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? Theme.of(context).colorScheme.primary;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: effectiveColor.withValues(alpha: 0.18),
      labelStyle: TextStyle(
        color: selected ? effectiveColor : null,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
      onSelected: (_) => onSelected(),
    );
  }
}
