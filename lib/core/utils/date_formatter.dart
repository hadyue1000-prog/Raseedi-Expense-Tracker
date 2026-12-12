/// تنسيق ومقارنة التواريخ والأشهر باللغة العربية.
class DateFormatter {
  DateFormatter._();

  static const List<String> arabicMonths = [
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static String monthKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    return '${date.year}-$m';
  }

  static bool isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String formatMonthYear(DateTime date) {
    return '${arabicMonths[date.month - 1]} ${date.year}';
  }

  static String formatShortDate(DateTime date) {
    return '${date.day} ${arabicMonths[date.month - 1]} ${date.year}';
  }

  static String formatDateTime(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${formatShortDate(date)} • $hour:$minute';
  }

  static String formatDayGroupHeader(DateTime date, {DateTime? now}) {
    final current = now ?? DateTime.now();
    if (isSameDay(date, current)) return 'اليوم';
    final yesterday = current.subtract(const Duration(days: 1));
    if (isSameDay(date, yesterday)) return 'أمس';
    return formatShortDate(date);
  }
}
