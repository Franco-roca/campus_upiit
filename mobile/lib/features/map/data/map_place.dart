/// Lugar del campus tal como lo necesita el mapa: un subconjunto de `public.places`.
///
/// Es deliberadamente mínimo y de solo lectura. Cuando se acuerde con Sprint 2 el
/// modelo compartido de lugares (CampusPlace en mobile/), este tipo se sustituye o
/// se construye a partir de él sin cambiar el visor.
class MapPlace {
  const MapPlace({
    required this.id,
    required this.qrCode,
    required this.name,
    required this.category,
    required this.zone,
    required this.building,
    required this.floor,
    required this.mapX,
    required this.mapY,
    this.active = true,
  });

  final String id;
  final String qrCode;
  final String name;
  final String category;
  final String? zone;
  final String? building;
  final int? floor;
  final double? mapX;
  final double? mapY;
  final bool active;

  /// `true` si `map_x` y `map_y` existen, son finitas y están en [0, 1].
  bool get hasValidPosition => _isNormalized(mapX) && _isNormalized(mapY);

  static bool _isNormalized(double? value) =>
      value != null && value.isFinite && value >= 0 && value <= 1;

  /// Construye el lugar desde una fila de `public.places`, tolerando valores NULL.
  factory MapPlace.fromMap(Map<String, dynamic> map) {
    String? text(String key) {
      final value = (map[key] as String?)?.trim();
      return (value == null || value.isEmpty) ? null : value;
    }

    return MapPlace(
      id: (map['id'] ?? '').toString(),
      qrCode: text('qr_code') ?? '',
      name: text('name') ?? 'Lugar sin nombre',
      category: text('category') ?? '',
      zone: text('zone'),
      building: text('building'),
      floor: (map['floor'] as num?)?.toInt(),
      mapX: (map['map_x'] as num?)?.toDouble(),
      mapY: (map['map_y'] as num?)?.toDouble(),
      active: (map['active'] as bool?) ?? true,
    );
  }

  /// Mismas etiquetas que el panel administrativo (CampusPlace.categoryLabel).
  String get categoryLabel {
    return switch (category) {
      'estacionamiento' => 'Estacionamiento',
      'acceso' => 'Acceso',
      'area_comun' => 'Área común',
      'laboratorio' => 'Laboratorio',
      'sanitarios' => 'Sanitarios',
      'administrativo' => 'Administrativo',
      'circulacion' => 'Circulación',
      'academico' => 'Académico',
      '' => 'Sin categoría',
      _ => category,
    };
  }

  /// Zona y planta legibles, p. ej. "Edificio principal · Planta alta".
  String get locationLabel {
    final zoneLabel = switch (zone) {
      'exterior' => 'Zona exterior',
      'edificio_principal' => 'Edificio principal',
      'patio_maniobras' => 'Patio de maniobras',
      _ => 'Sin zona',
    };
    final floorLabel = switch (floor) {
      0 => 'planta baja',
      1 => 'planta alta',
      _ => null,
    };
    return floorLabel == null ? zoneLabel : '$zoneLabel · $floorLabel';
  }
}
