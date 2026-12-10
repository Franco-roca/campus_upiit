/// Modelo de actividad o evento publicado dentro del campus (`public.events`).
///
/// Contempla todos los campos opcionales (`place_id`, `end_date`, `image_url`)
/// definidos en el modelo relacional del proyecto.
class CampusEvent {
  const CampusEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.startDate,
    required this.active,
    required this.createdAt,
    this.endDate,
    this.placeId,
    this.placeName,
    this.placeZone,
    this.placeBuilding,
    this.placeFloor,
    this.imageUrl,
  });

  final String id;
  final String title;
  final String description;
  final DateTime startDate;
  final DateTime? endDate;
  final String? placeId;
  final String? placeName;
  final String? placeZone;
  final String? placeBuilding;
  final int? placeFloor;
  final String? imageUrl;
  final bool active;
  final DateTime createdAt;

  /// Devuelve una ubicación legible combinando el lugar y su planta/zona.
  String get formattedLocation {
    final name = (placeName ?? '').trim();
    if (name.isEmpty) return 'Campus UPIIT';

    final floorLabel = switch (placeFloor) {
      0 => 'Planta baja',
      1 => 'Planta alta',
      _ => null,
    };

    if (floorLabel != null) {
      return '$name · $floorLabel';
    }

    final zoneLabel = switch (placeZone) {
      'exterior' => 'Zona exterior',
      'edificio_principal' => 'Edificio principal',
      'patio_maniobras' => 'Patio de maniobras',
      _ => null,
    };

    if (zoneLabel != null &&
        !name.toLowerCase().contains(zoneLabel.toLowerCase())) {
      return '$name · $zoneLabel';
    }

    return name;
  }

  bool isOngoingOrUpcoming(DateTime reference) {
    if (!active) return false;
    if (endDate != null) {
      return !endDate!.isBefore(reference);
    }
    final startOfDay = DateTime(reference.year, reference.month, reference.day);
    return !startDate.toLocal().isBefore(startOfDay);
  }

  factory CampusEvent.fromMap(Map<String, dynamic> map) {
    final placeData = map['places'];
    Map<String, dynamic>? placeMap;
    if (placeData is Map<String, dynamic>) {
      placeMap = placeData;
    }

    final rawEnd = map['end_date'];
    final rawImage = (map['image_url'] as String?)?.trim();

    return CampusEvent(
      id: map['id'] as String,
      title: ((map['title'] as String?) ?? '').trim(),
      description: ((map['description'] as String?) ?? '').trim(),
      placeId: map['place_id'] as String?,
      placeName: placeMap?['name'] as String?,
      placeZone: placeMap?['zone'] as String?,
      placeBuilding: placeMap?['building'] as String?,
      placeFloor: placeMap?['floor'] as int?,
      startDate: DateTime.parse(map['start_date'] as String),
      endDate: rawEnd is String && rawEnd.isNotEmpty
          ? DateTime.tryParse(rawEnd)
          : null,
      imageUrl: (rawImage != null && rawImage.isNotEmpty) ? rawImage : null,
      active: (map['active'] as bool?) ?? true,
      createdAt: map['created_at'] is String
          ? DateTime.tryParse(map['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
