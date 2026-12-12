/// تنسيق ومقارنة التواريخ والأشهر بالعربية والإنجليزية.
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

  static const List<String> englishMonths = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> englishShortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String monthName(int month, {bool isArabic = true, bool short = false}) {
    if (isArabic) return arabicMonths[month - 1];
    return short ? englishShortMonths[month - 1] : englishMonths[month - 1];
  }

  static String monthKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    return '${date.year}-$m';
  }

  static bool isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static String formatMonthYear(DateTime date, {bool isArabic = true}) {
    return '${monthName(date.month, isArabic: isArabic)} ${date.year}';
  }

  static String formatShortDate(DateTime date, {bool isArabic = true}) {
    return '${date.day} ${monthName(date.month, isArabic: isArabic, short: !isArabic)} ${date.year}';
  }

  static String formatDateTime(DateTime date, {bool isArabic = true}) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '${formatShortDate(date, isArabic: isArabic)} • $hour:$minute';
  }

  static String formatDayGroupHeader(
    DateTime date, {
    DateTime? now,
    bool isArabic = true,
  }) {
    final current = now ?? DateTime.now();
    if (isSameDay(date, current)) return isArabic ? 'اليوم' : 'Today';
    final yesterday = current.subtract(const Duration(days: 1));
    if (isSameDay(date, yesterday)) return isArabic ? 'أمس' : 'Yesterday';
    return formatShortDate(date, isArabic: isArabic);
  }
}
