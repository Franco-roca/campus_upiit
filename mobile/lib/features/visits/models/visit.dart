import 'package:flutter/foundation.dart';

import '../../catalog/models/place.dart';

/// Método con el que se registró una visita (`public.visits.method`).
enum VisitMethod {
  qr,
  map,
  ar;

  /// Valor de la columna `method` y del parámetro `p_method` de `register_visit`.
  String get value => name;

  /// Etiqueta para el visitante.
  String get label => switch (this) {
    qr => 'Código QR',
    map => 'Mapa',
    ar => 'Realidad aumentada',
  };

  /// `null` si [raw] no es uno de los valores del `check` de la tabla.
  static VisitMethod? tryParse(Object? raw) {
    for (final method in values) {
      if (method.value == raw) return method;
    }
    return null;
  }

  /// Como [tryParse], pero lanza [FormatException] con un valor no permitido.
  static VisitMethod parse(Object? raw) =>
      tryParse(raw) ??
      (throw FormatException('Método de visita no permitido: $raw'));
}

/// Una fila de `public.visits`, con la instalación asociada si es visible.
///
/// [visitedAt] siempre está en UTC (la base usa `timestamptz`); para mostrarla
/// usa [visitedAtLocal].
@immutable
class Visit {
  Visit({
    required this.id,
    required this.placeId,
    required this.method,
    required DateTime visitedAt,
    this.userId,
    this.place,
    this.isDemo = false,
  }) : visitedAt = visitedAt.toUtc();

  /// Texto del historial cuando la instalación ya no es visible (inactiva o
  /// sin permiso de lectura): el registro se conserva.
  static const String unavailablePlaceName = 'Instalación no disponible';

  final String id;

  /// Solo informativo: la identidad real la decide la sesión, nunca este campo.
  final String? userId;
  final String placeId;
  final VisitMethod method;
  final DateTime visitedAt;

  /// Instalación unida al consultar; `null` si dejó de ser visible.
  final Place? place;

  /// Registro en memoria del modo demostración: nunca se envía a Supabase.
  final bool isDemo;

  DateTime get visitedAtLocal => visitedAt.toLocal();

  bool get isPlaceAvailable => place?.active ?? false;

  String get placeName => isPlaceAvailable ? place!.name : unavailablePlaceName;

  /// Fila de `visits` (con `places(...)` anidado opcional, como en §9.10 de
  /// `docs/integracion.md`). Lanza [FormatException] si falta un dato esencial.
  factory Visit.fromMap(Map<String, dynamic> map) {
    final id = map['id'];
    final placeId = map['place_id'] ?? (map['places'] as Map?)?['id'];
    final visitedAt = DateTime.tryParse('${map['visited_at']}');
    if (id is! String || placeId is! String || visitedAt == null) {
      throw FormatException('Fila de visita incompleta: $map');
    }
    final nested = map['places'];
    return Visit(
      id: id,
      userId: map['user_id'] as String?,
      placeId: placeId,
      method: VisitMethod.parse(map['method']),
      visitedAt: visitedAt,
      place: nested is Map<String, dynamic> ? Place.fromMap(nested) : null,
    );
  }

  Visit copyWith({Place? Function()? place}) => Visit(
    id: id,
    userId: userId,
    placeId: placeId,
    method: method,
    visitedAt: visitedAt,
    place: place != null ? place() : this.place,
    isDemo: isDemo,
  );

  @override
  bool operator ==(Object other) =>
      other is Visit && other.id == id && other.isDemo == isDemo;

  @override
  int get hashCode => Object.hash(id, isDemo);
}
