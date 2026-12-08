import 'hijri_date.dart';

class IslamicOccasion {
  const IslamicOccasion({
    required this.title,
    required this.subtitle,
    required this.isFastingDay,
  });

  final String title;
  final String subtitle;
  final bool isFastingDay;
}

/// Evaluates voluntary fasting days (Monday, Thursday, White Days 13-15 Hijri)
/// and key Islamic occasions using [HijriDate].
class HijriOccasions {
  const HijriOccasions._();

  static IslamicOccasion? forDate(DateTime date, {int hijriAdjustment = 0}) {
    final h = HijriDate.fromDateTime(date, dayAdjustment: hijriAdjustment);

    if (h.month == 9) {
      return IslamicOccasion(
        title: 'شهر رمضان المبارك · اليوم ${h.day}',
        subtitle: 'تقبّل الله صيامكم وقيامكم وتلاوتكم للقرآن.',
        isFastingDay: true,
      );
    }
    if (h.month == 12 && h.day == 9) {
      return const IslamicOccasion(
        title: 'يوم عرفة',
        subtitle: 'صيامه يكفّر السنة الماضية والباقية — أكثر من الدعاء.',
        isFastingDay: true,
      );
    }
    if (h.month == 1 && (h.day == 9 || h.day == 10)) {
      return IslamicOccasion(
        title: h.day == 10 ? 'يوم عاشوراء' : 'يوم تاسوعاء',
        subtitle: 'من أحب أيام الصيام التطوعي في شهر الله المحرم.',
        isFastingDay: true,
      );
    }
    if (h.day >= 13 && h.day <= 15) {
      return IslamicOccasion(
        title: 'الأيام البيض (${h.day} ${h.monthName})',
        subtitle: 'صيام ثلاثة أيام من كل شهر كصيام الدهر.',
        isFastingDay: true,
      );
    }
    if (date.weekday == DateTime.friday) {
      return const IslamicOccasion(
        title: 'جمعة مباركة',
        subtitle: 'لا تنسَ قراءة سورة الكهف والإكثار من الصلاة على النبي ﷺ.',
        isFastingDay: false,
      );
    }
    if (date.weekday == DateTime.monday || date.weekday == DateTime.thursday) {
      final dayName = date.weekday == DateTime.monday ? 'الإثنين' : 'الخميس';
      return IslamicOccasion(
        title: 'صيام التطوع · يوم $dayName',
        subtitle: 'تُعرض فيه الأعمال على الله، هنيئًا لمن صام أو تصدّق.',
        isFastingDay: true,
      );
    }
    return null;
  }

  /// Returns the next upcoming White Day (13th of current or next Hijri month).
  static String nextWhiteDayHint(DateTime date, {int hijriAdjustment = 0}) {
    final h = HijriDate.fromDateTime(date, dayAdjustment: hijriAdjustment);
    if (h.day < 13) {
      final diff = 13 - h.day;
      return 'الأيام البيض بعد $diff ${diff == 1 ? 'يوم' : 'أيام'} (${h.monthName})';
    }
    if (h.day <= 15) {
      return 'نحن في الأيام البيض الآن (${h.day} ${h.monthName})';
    }
    final remaining = (30 - h.day) + 13;
    return 'الأيام البيض القادمة بعد قرابة $remaining يومًا';
  }
}
