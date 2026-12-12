import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../config/app_theme.dart';
import '../core/l10n/app_localizations.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import '../providers/transaction_provider.dart';

class ChartSlice {
  final String label;
  final double value;
  final Color color;

  const ChartSlice({
    required this.label,
    required this.value,
    required this.color,
  });
}

/// رسم دائري (Donut Chart) لتوزيع المصروفات حسب التصنيف.
class CategoryDonutChart extends StatelessWidget {
  final List<ChartSlice> slices;
  final AppCurrency currency;

  const CategoryDonutChart({
    super.key,
    required this.slices,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final total = slices.fold<double>(0, (sum, s) => sum + s.value);
    if (slices.isEmpty || total <= 0) {
      return const SizedBox.shrink();
    }

    return Column(
      children: [
        SizedBox(
          height: 190,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(180, 180),
                painter: _DonutPainter(
                  slices: slices,
                  total: total,
                  gapColor: Theme.of(context).cardTheme.color ??
                      Theme.of(context).colorScheme.surface,
                ),
              ),
              SizedBox(
                width: 108,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      l10n.totalSpending,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        CurrencyFormatter.format(
                          total,
                          currency,
                          isArabic: l10n.isArabic,
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...slices.map((slice) {
          final pct = (slice.value / total) * 100;
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: slice.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        slice.label,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      '${pct.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      CurrencyFormatter.format(
                        slice.value,
                        currency,
                        isArabic: l10n.isArabic,
                      ),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: slice.color,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (slice.value / total).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor:
                        Theme.of(context).colorScheme.surfaceContainerHighest,
                    valueColor: AlwaysStoppedAnimation<Color>(slice.color),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<ChartSlice> slices;
  final double total;
  final Color gapColor;

  _DonutPainter({
    required this.slices,
    required this.total,
    required this.gapColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 14;
    const strokeWidth = 26.0;
    final rect = Rect.fromCircle(center: center, radius: radius);

    double startAngle = -math.pi / 2;
    for (final slice in slices) {
      final sweep = (slice.value / total) * 2 * math.pi;
      final paint = Paint()
        ..color = slice.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(rect, startAngle, sweep, false, paint);

      if (slices.length > 1) {
        final dividerPaint = Paint()
          ..color = gapColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        final x = center.dx + (radius + strokeWidth / 2) * math.cos(startAngle);
        final y = center.dy + (radius + strokeWidth / 2) * math.sin(startAngle);
        final ix =
            center.dx + (radius - strokeWidth / 2) * math.cos(startAngle);
        final iy =
            center.dy + (radius - strokeWidth / 2) * math.sin(startAngle);
        canvas.drawLine(Offset(ix, iy), Offset(x, y), dividerPaint);
      }
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.slices != slices || oldDelegate.total != total;
}

/// رسم أعمدة لمقارنة الدخل والمصروفات عبر آخر عدة أشهر.
class MonthlyComparisonBarChart extends StatelessWidget {
  final List<MonthlySummary> summaries;

  const MonthlyComparisonBarChart({
    super.key,
    required this.summaries,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    double maxVal = 0;
    for (final s in summaries) {
      if (s.income > maxVal) maxVal = s.income;
      if (s.expense > maxVal) maxVal = s.expense;
    }

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _legendDot(l10n.income, AppTheme.incomeColor),
            const SizedBox(width: 20),
            _legendDot(l10n.expenses, AppTheme.expenseColor),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 160,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: summaries.map((summary) {
              final incH = maxVal > 0 ? (summary.income / maxVal) * 115 : 0.0;
              final expH = maxVal > 0 ? (summary.expense / maxVal) * 115 : 0.0;
              final monthLabel = DateFormatter.monthName(
                summary.month.month,
                isArabic: l10n.isArabic,
                short: true,
              );

              return Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        _bar(incH, AppTheme.incomeColor),
                        const SizedBox(width: 4),
                        _bar(expH, AppTheme.expenseColor),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      monthLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _bar(double height, Color color) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 11,
      height: height.clamp(4.0, 115.0),
      decoration: BoxDecoration(
        color: height > 0 ? color : color.withValues(alpha: 0.15),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
      ),
    );
  }

  Widget _legendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
