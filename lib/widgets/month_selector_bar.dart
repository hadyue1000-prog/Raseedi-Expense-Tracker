import 'package:flutter/material.dart';
import '../core/utils/date_formatter.dart';

/// شريط تنقّل بين الأشهر يُستخدم لتصفية الرئيسية والعمليات والإحصائيات والميزانية.
class MonthSelectorBar extends StatelessWidget {
  final DateTime selectedMonth;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback? onResetToCurrent;

  const MonthSelectorBar({
    super.key,
    required this.selectedMonth,
    required this.onPrevious,
    required this.onNext,
    this.onResetToCurrent,
  });

  @override
  Widget build(BuildContext context) {
    final isCurrentMonth = DateFormatter.isSameMonth(
      selectedMonth,
      DateTime.now(),
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Row(
          children: [
            IconButton(
              tooltip: 'الشهر السابق',
              onPressed: onPrevious,
              icon: const Icon(Icons.navigate_before),
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: !isCurrentMonth ? onResetToCurrent : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        DateFormatter.formatMonthYear(selectedMonth),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (!isCurrentMonth && onResetToCurrent != null)
                        Text(
                          'اضغط للعودة للشهر الحالي',
                          style: TextStyle(
                            fontSize: 10,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'الشهر التالي',
              onPressed: onNext,
              icon: const Icon(Icons.navigate_next),
            ),
          ],
        ),
      ),
    );
  }
}
