import 'campus_clock_rules.dart'
    if (dart.library.js_interop) 'campus_clock_web.dart' as impl;

/// Zona horaria del campus para estadísticas (la misma que `admin_visit_stats`).
const String campusTimeZone = 'America/Mexico_City';

/// Fecha de calendario de [instant] en America/Mexico_City, como
/// `DateTime.utc(año, mes, día)`. En el navegador usa la base IANA del propio
/// navegador (`Intl.DateTimeFormat`); fuera de él, las reglas de
/// `campus_clock_rules.dart`.
DateTime campusDate(DateTime instant) => impl.campusDate(instant);
