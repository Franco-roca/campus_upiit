/// Formateador ligero de fechas en español para horarios y eventos del campus.
class CampusDateFormatter {
  CampusDateFormatter._();

  static const List<String> _monthsShort = <String>[
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  static const List<String> _monthsFull = <String>[
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];

  static const List<String> _weekdaysShort = <String>[
    'Lun',
    'Mar',
    'Mié',
    'Jue',
    'Vie',
    'Sáb',
    'Dom',
  ];

  static String formatTime(DateTime dt) {
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Ejemplo: `Hoy · 11:00 – 13:00` o `Jue 12 dic · 10:30`
  static String formatEventSchedule(DateTime start, DateTime? end) {
    final localStart = start.toLocal();
    final localEnd = end?.toLocal();
    final now = DateTime.now();

    final dayLabel = _relativeDayOrShortDate(localStart, now);
    final startClock = formatTime(localStart);

    if (localEnd == null) {
      return '$dayLabel · $startClock';
    }

    final sameDay = localStart.year == localEnd.year &&
        localStart.month == localEnd.month &&
        localStart.day == localEnd.day;

    if (sameDay) {
      return '$dayLabel · $startClock – ${formatTime(localEnd)}';
    }

    final endLabel = _relativeDayOrShortDate(localEnd, now);
    return '$dayLabel, $startClock – $endLabel, ${formatTime(localEnd)}';
  }

  /// Ejemplo: `12 de diciembre de 2026`
  static String formatFullDate(DateTime date) {
    final local = date.toLocal();
    final month = _monthsFull[local.month - 1];
    return '${local.day} de $month de ${local.year}';
  }

  static String _relativeDayOrShortDate(DateTime target, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final targetDay = DateTime(target.year, target.month, target.day);
    final diffDays = targetDay.difference(today).inDays;

    if (diffDays == 0) return 'Hoy';
    if (diffDays == 1) return 'Mañana';

    final weekday = _weekdaysShort[target.weekday - 1];
    final month = _monthsShort[target.month - 1];
    return '$weekday ${target.day} $month';
  }
}
