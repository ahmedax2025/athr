/// Pure-Dart Islamic civil/tabular Hijri calendar conversion and Arabic
/// date formatting. Deterministic and offline without platform dependencies.
class HijriDate {
  const HijriDate(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  static const monthNames = <String>[
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  static const gregorianMonthNames = <String>[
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

  static const weekdayNames = <String>[
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  /// Converts a local [DateTime] to a tabular Islamic (Kuwaiti-style) Hijri date.
  static HijriDate fromDateTime(DateTime date, {int dayAdjustment = 0}) {
    final target = DateTime(date.year, date.month, date.day)
        .add(Duration(days: dayAdjustment));
    final jd = _gregorianToJulianDay(target.year, target.month, target.day);
    final l0 = jd - 1948440 + 10632;
    final n = ((l0 - 1) / 10631).floor();
    var l = l0 - 10631 * n + 354;
    final j = ((10985 - l) / 5316).floor() * ((50 * l) / 17719).floor() +
        (l / 5670).floor() * ((43 * l) / 15238).floor();
    l = l -
        ((30 - j) / 15).floor() * ((17719 * j) / 50).floor() -
        (j / 16).floor() * ((15238 * j) / 43).floor() +
        29;
    final m = ((24 * l) / 709).floor();
    final d = l - ((709 * m) / 24).floor();
    final y = 30 * n + j - 30;
    return HijriDate(y, m, d);
  }

  static int _gregorianToJulianDay(int year, int month, int day) {
    final a = ((14 - month) / 12).floor();
    final y = year + 4800 - a;
    final m = month + 12 * a - 3;
    return day +
        ((153 * m + 2) / 5).floor() +
        365 * y +
        (y / 4).floor() -
        (y / 100).floor() +
        (y / 400).floor() -
        32045;
  }

  String get monthName =>
      monthNames[(month - 1).clamp(0, monthNames.length - 1)];

  static String weekdayArabic(DateTime date) =>
      weekdayNames[(date.weekday - 1).clamp(0, weekdayNames.length - 1)];

  static String formatHijri(DateTime date, {int adjustment = 0}) {
    final h = fromDateTime(date, dayAdjustment: adjustment);
    return '${weekdayArabic(date)} ${h.day} ${h.monthName} ${h.year} هـ';
  }

  static String formatGregorian(DateTime date) =>
      '${date.day} ${gregorianMonthNames[date.month - 1]} ${date.year} م';
}

String dayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
