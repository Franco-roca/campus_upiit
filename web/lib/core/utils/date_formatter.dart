import 'package:intl/intl.dart';

/// Utilidades de formato legible de fechas en español (México).
class CampusDateFormatter {
  CampusDateFormatter._();

  static final DateFormat _shortDate = DateFormat('d MMM y', 'es_MX');
  static final DateFormat _dateTime = DateFormat('d MMM y · HH:mm', 'es_MX');

  static String formatShortDate(DateTime date) {
    final local = date.toLocal();
    try {
      return _shortDate.format(local);
    } catch (_) {
      return '${local.day.toString().padLeft(2, '0')}/'
          '${local.month.toString().padLeft(2, '0')}/${local.year}';
    }
  }

  static String formatDateTime(DateTime date) {
    final local = date.toLocal();
    try {
      return _dateTime.format(local);
    } catch (_) {
      return '${formatShortDate(local)} '
          '${local.hour.toString().padLeft(2, '0')}:'
          '${local.minute.toString().padLeft(2, '0')}';
    }
  }
}
