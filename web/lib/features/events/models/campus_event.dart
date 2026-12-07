/// Modelo completo de un evento del campus (`public.events`).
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
    this.imageUrl,
    this.createdBy,
  });

  final String id;
  final String title;
  final String description;
  final DateTime startDate;
  final DateTime? endDate;
  final String? placeId;
  final String? placeName;
  final String? imageUrl;
  final bool active;
  final String? createdBy;
  final DateTime createdAt;

  bool get isUpcoming {
    final now = DateTime.now();
    if (endDate != null) {
      return !endDate!.isBefore(now);
    }
    return !startDate.isBefore(DateTime(now.year, now.month, now.day));
  }

  factory CampusEvent.fromMap(Map<String, dynamic> map) {
    final placeData = map['places'];
    String? placeName;
    if (placeData is Map<String, dynamic>) {
      placeName = placeData['name'] as String?;
    }
    final rawImage = (map['image_url'] as String?)?.trim();
    final rawEnd = map['end_date'];

    return CampusEvent(
      id: map['id'] as String,
      title: ((map['title'] as String?) ?? '').trim(),
      description: ((map['description'] as String?) ?? '').trim(),
      placeId: map['place_id'] as String?,
      placeName: placeName,
      startDate: DateTime.parse(map['start_date'] as String),
      endDate: rawEnd is String && rawEnd.isNotEmpty
          ? DateTime.tryParse(rawEnd)
          : null,
      imageUrl: (rawImage != null && rawImage.isNotEmpty) ? rawImage : null,
      active: (map['active'] as bool?) ?? true,
      createdBy: map['created_by'] as String?,
      createdAt: map['created_at'] is String
          ? DateTime.tryParse(map['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  CampusEvent copyWith({
    String? title,
    String? description,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    String? placeId,
    bool clearPlaceId = false,
    String? placeName,
    String? imageUrl,
    bool clearImageUrl = false,
    bool? active,
  }) {
    return CampusEvent(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      placeId: clearPlaceId ? null : (placeId ?? this.placeId),
      placeName: clearPlaceId ? null : (placeName ?? this.placeName),
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
      active: active ?? this.active,
      createdBy: createdBy,
      createdAt: createdAt,
    );
  }
}
