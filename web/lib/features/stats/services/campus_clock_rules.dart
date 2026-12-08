/// America/Mexico_City fuera del navegador (pruebas en la VM de Dart), según
/// las reglas de la base IANA: UTC−6; de 2002 a 2022, horario de verano UTC−5
/// del primer domingo de abril al último domingo de octubre, a las 02:00
/// locales. México lo suprimió el 30 de octubre de 2022.
// shortcut: anteriores a 2002 se tratan como UTC−6; si México cambia de nuevo
// sus reglas, actualizar aquí (el navegador ya usa la base IANA).
DateTime campusDate(DateTime instant) {
  final utc = instant.toUtc();
  final local = utc.subtract(Duration(hours: _summer(utc) ? 5 : 6));
  return DateTime.utc(local.year, local.month, local.day);
}

bool _summer(DateTime utc) {
  final y = utc.year;
  if (y < 2002 || y > 2022) return false;
  // Inicio: primer domingo de abril, 02:00 UTC−6 = 08:00 UTC.
  final april = DateTime.utc(y, 4, 1);
  final start = april.add(Duration(days: (7 - april.weekday % 7) % 7, hours: 8));
  // Fin: último domingo de octubre, 02:00 UTC−5 = 07:00 UTC.
  final oct31 = DateTime.utc(y, 10, 31);
  final end = oct31.subtract(Duration(days: oct31.weekday % 7)).add(const Duration(hours: 7));
  return !utc.isBefore(start) && utc.isBefore(end);
}
