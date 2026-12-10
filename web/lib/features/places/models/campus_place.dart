/// Modelo completo de un lugar del campus (`public.places`).
class CampusPlace {
  const CampusPlace({
    required this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.qrCode,
    required this.active,
    required this.createdAt,
    required this.updatedAt,
    this.imageUrl,
    this.modelUrl,
    this.latitude,
    this.longitude,
    this.mapX,
    this.mapY,
    this.createdBy,
    this.zone,
    this.building,
    this.floor,
  });

  final String id;
  final String name;
  final String description;
  final String category;
  final String? imageUrl;
  final String? modelUrl;
  final double? latitude;
  final double? longitude;
  final double? mapX;
  final double? mapY;
  final String qrCode;
  final bool active;
  final String? createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String? zone;
  final String? building;
  final int? floor;

  static const List<String> allowedCategories = <String>[
    'estacionamiento',
    'acceso',
    'area_comun',
    'laboratorio',
    'sanitarios',
    'administrativo',
    'circulacion',
    'academico',
  ];

  static const List<String> allowedZones = <String>[
    'exterior',
    'edificio_principal',
    'patio_maniobras',
  ];

  static String categoryLabel(String category) {
    return switch (category) {
      'estacionamiento' => 'Estacionamiento',
      'acceso' => 'Acceso',
      'area_comun' => 'Área común',
      'laboratorio' => 'Laboratorio',
      'sanitarios' => 'Sanitarios',
      'administrativo' => 'Administrativo',
      'circulacion' => 'Circulación',
      'academico' => 'Académico',
      _ => category,
    };
  }

  static String zoneLabel(String? zone) {
    return switch (zone) {
      'exterior' => 'Zona exterior',
      'edificio_principal' => 'Edificio principal',
      'patio_maniobras' => 'Patio de maniobras',
      _ => 'Sin zona',
    };
  }

  static String floorLabel(int? floor) {
    return switch (floor) {
      0 => 'Planta baja',
      1 => 'Planta alta',
      _ => 'Sin nivel',
    };
  }

  String get formattedLocation {
    final z = zoneLabel(zone);
    if (floor != null) {
      return '$z · ${floorLabel(floor)}';
    }
    return z;
  }

  bool get hasImage => (imageUrl ?? '').trim().isNotEmpty;
  bool get hasModel => (modelUrl ?? '').trim().isNotEmpty;

  factory CampusPlace.fromMap(Map<String, dynamic> map) {
    final rawImage = (map['image_url'] as String?)?.trim();
    final rawModel = (map['model_url'] as String?)?.trim();
    final rawZone = (map['zone'] as String?)?.trim();
    final rawBuilding = (map['building'] as String?)?.trim();

    return CampusPlace(
      id: map['id'] as String,
      name: ((map['name'] as String?) ?? '').trim(),
      description: ((map['description'] as String?) ?? '').trim(),
      category: ((map['category'] as String?) ?? 'academico').trim(),
      imageUrl: (rawImage != null && rawImage.isNotEmpty) ? rawImage : null,
      modelUrl: (rawModel != null && rawModel.isNotEmpty) ? rawModel : null,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      mapX: (map['map_x'] as num?)?.toDouble(),
      mapY: (map['map_y'] as num?)?.toDouble(),
      qrCode: ((map['qr_code'] as String?) ?? '').trim(),
      active: (map['active'] as bool?) ?? true,
      createdBy: map['created_by'] as String?,
      createdAt: map['created_at'] is String
          ? DateTime.tryParse(map['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      updatedAt: map['updated_at'] is String
          ? DateTime.tryParse(map['updated_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      zone: (rawZone != null && rawZone.isNotEmpty) ? rawZone : null,
      building: (rawBuilding != null && rawBuilding.isNotEmpty)
          ? rawBuilding
          : null,
      floor: (map['floor'] as num?)?.toInt(),
    );
  }

  CampusPlace copyWith({
    String? name,
    String? description,
    String? category,
    String? imageUrl,
    bool clearImageUrl = false,
    String? modelUrl,
    bool clearModelUrl = false,
    double? latitude,
    bool clearLatitude = false,
    double? longitude,
    bool clearLongitude = false,
    double? mapX,
    bool clearMapX = false,
    double? mapY,
    bool clearMapY = false,
    String? qrCode,
    bool? active,
    String? zone,
    bool clearZone = false,
    String? building,
    bool clearBuilding = false,
    int? floor,
    bool clearFloor = false,
    DateTime? updatedAt,
  }) {
    return CampusPlace(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
      modelUrl: clearModelUrl ? null : (modelUrl ?? this.modelUrl),
      latitude: clearLatitude ? null : (latitude ?? this.latitude),
      longitude: clearLongitude ? null : (longitude ?? this.longitude),
      mapX: clearMapX ? null : (mapX ?? this.mapX),
      mapY: clearMapY ? null : (mapY ?? this.mapY),
      qrCode: qrCode ?? this.qrCode,
      active: active ?? this.active,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      zone: clearZone ? null : (zone ?? this.zone),
      building: clearBuilding ? null : (building ?? this.building),
      floor: clearFloor ? null : (floor ?? this.floor),
    );
  }
}
