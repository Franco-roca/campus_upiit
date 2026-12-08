/// Periodo de calendario de America/Mexico_City, semiabierto [from, to).
/// Las fechas se guardan como `DateTime.utc(año, mes, día)`: solo importa el
/// día, nunca la zona del navegador.
class StatsPeriod {
  StatsPeriod(DateTime from, DateTime to, {this.presetDays})
      : from = _day(from),
        to = _day(to);

  /// Los últimos [days] días hasta [today] incluido.
  factory StatsPeriod.lastDays(int days, DateTime today) {
    final to = _day(today).add(const Duration(days: 1));
    return StatsPeriod(to.subtract(Duration(days: days)), to, presetDays: days);
  }

  /// Del día [first] al día [last], ambos incluidos.
  factory StatsPeriod.inclusive(DateTime first, DateTime last) =>
      StatsPeriod(first, _day(last).add(const Duration(days: 1)));

  static const int maxDays = 366;

  final DateTime from;
  final DateTime to;

  /// 7, 30 o 90 si viene de un periodo predefinido; `null` si es personalizado.
  final int? presetDays;

  int get days => to.difference(from).inDays;
  DateTime get lastDay => to.subtract(const Duration(days: 1));
  bool get isValid => days >= 1 && days <= maxDays;

  static DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);
  static String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is StatsPeriod && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}

class PlaceVisitStat {
  const PlaceVisitStat({
    required this.placeId,
    required this.placeName,
    required this.zone,
    required this.count,
    this.active = true,
  });

  final String placeId;
  final String placeName;
  final String? zone;
  final int count;

  /// `false` si la instalación está hoy inactiva: sus visitas históricas cuentan.
  final bool active;
}

class UnvisitedPlace {
  const UnvisitedPlace({required this.placeId, required this.name, this.zone});
  final String placeId;
  final String name;
  final String? zone;
}

/// Resultado de `admin_visit_stats` (contrato en
/// `mobile/lib/features/visits/README.md` y en la migración candidata 011).
class VisitStats {
  const VisitStats({
    required this.period,
    required this.totalVisits,
    required this.uniqueVisitors,
    required this.byMethod,
    required this.byZone,
    required this.byPlace,
    required this.topPlaces,
    required this.byDay,
    required this.unvisitedActivePlaces,
    required this.inactivePlaceVisits,
  });

  static const List<String> knownMethods = <String>['qr', 'map', 'ar'];

  final StatsPeriod period;
  final int totalVisits;
  final int uniqueVisitors;

  /// Siempre `qr`, `map` y `ar`; un método desconocido se conserva con su
  /// nombre (nunca se suma a `qr`).
  final Map<String, int> byMethod;
  final List<({String? zone, int visits})> byZone;
  final List<PlaceVisitStat> byPlace;
  final List<PlaceVisitStat> topPlaces;
  final List<({DateTime date, int visits})> byDay;
  final List<UnvisitedPlace> unvisitedActivePlaces;
  final int inactivePlaceVisits;

  Map<String, int> get unknownMethods => <String, int>{
        for (final e in byMethod.entries)
          if (!knownMethods.contains(e.key)) e.key: e.value,
      };

  /// Valida la respuesta contra el periodo pedido; [FormatException] si no
  /// cumple el contrato o sus cifras no cuadran entre sí.
  factory VisitStats.fromJson(Object? json, StatsPeriod requested) {
    if (json is! Map) _invalid('no es un objeto');
    if (json['from'] != StatsPeriod.iso(requested.from) ||
        json['to'] != StatsPeriod.iso(requested.to)) {
      _invalid('periodo distinto del solicitado');
    }

    final total = _count(json['total_visits']);
    final methods = json['by_method'];
    if (methods is! Map || !knownMethods.every(methods.containsKey)) {
      _invalid('by_method');
    }
    final byMethod = <String, int>{
      for (final e in methods.entries) '${e.key}': _count(e.value),
    };

    final byZone = <({String? zone, int visits})>[
      for (final z in _list(json['by_zone']))
        (zone: _optText(_map(z)['zone']), visits: _count(_map(z)['visits'])),
    ];
    List<PlaceVisitStat> places(Object? raw) => <PlaceVisitStat>[
          for (final p in _list(raw))
            PlaceVisitStat(
              placeId: _text(_map(p)['place_id']),
              placeName: _text(_map(p)['name']),
              zone: _optText(_map(p)['zone']),
              active: _bool(_map(p)['active']),
              count: _count(_map(p)['visits']),
            ),
        ];
    final byPlace = places(json['by_place']);

    final byDay = <({DateTime date, int visits})>[];
    for (final d in _list(json['by_day'])) {
      final date = DateTime.tryParse('${_map(d)['date']}T00:00:00Z');
      final expected = requested.from.add(Duration(days: byDay.length));
      if (date == null || date != expected) _invalid('by_day no es consecutivo');
      byDay.add((date: date, visits: _count(_map(d)['visits'])));
    }
    if (byDay.length != requested.days) _invalid('by_day incompleto');

    int sum(Iterable<int> xs) => xs.fold(0, (a, b) => a + b);
    if (sum(byMethod.values) != total ||
        sum(byZone.map((z) => z.visits)) != total ||
        sum(byPlace.map((p) => p.count)) != total ||
        sum(byDay.map((d) => d.visits)) != total) {
      _invalid('los desgloses no suman el total');
    }

    return VisitStats(
      period: requested,
      totalVisits: total,
      uniqueVisitors: _count(json['unique_visitors']),
      byMethod: byMethod,
      byZone: byZone,
      byPlace: byPlace,
      topPlaces: places(json['top_places']),
      byDay: byDay,
      unvisitedActivePlaces: <UnvisitedPlace>[
        for (final p in _list(json['unvisited_active_places']))
          UnvisitedPlace(
            placeId: _text(_map(p)['place_id']),
            name: _text(_map(p)['name']),
            zone: _optText(_map(p)['zone']),
          ),
      ],
      inactivePlaceVisits: _count(json['inactive_place_visits']),
    );
  }

  static Never _invalid(String what) =>
      throw FormatException('Respuesta de admin_visit_stats no válida: $what');
  static int _count(Object? v) => v is int && v >= 0 ? v : _invalid('conteo $v');
  static String _text(Object? v) => v is String && v.isNotEmpty ? v : _invalid('texto $v');
  static String? _optText(Object? v) => v == null || v is String ? v as String? : _invalid('texto $v');
  static bool _bool(Object? v) => v is bool ? v : _invalid('booleano $v');
  static List<Object?> _list(Object? v) => v is List ? v : _invalid('lista $v');
  static Map<Object?, Object?> _map(Object? v) => v is Map ? v : _invalid('objeto $v');
}
