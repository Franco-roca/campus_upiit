import 'package:flutter/material.dart';

/// Modelo de un lugar o instalación del campus (`public.places`).
///
/// Mapea exactamente las columnas descritas en `docs/modelo-datos.md` y
/// tolera que los campos opcionales lleguen en `null` desde PostgreSQL.
@immutable
class Place {
  const Place({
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
  final String qrCode;
  final bool active;
  final DateTime createdAt;
  final DateTime updatedAt;

  final String? imageUrl;
  final String? modelUrl;
  final double? latitude;
  final double? longitude;
  final double? mapX;
  final double? mapY;
  final String? createdBy;
  final String? zone;
  final String? building;
  final int? floor;

  /// Columnas que se solicitan a Supabase (evita depender de `select('*')`).
  static const String selectColumns =
      'id, name, description, category, image_url, model_url, latitude, '
      'longitude, map_x, map_y, qr_code, active, created_by, created_at, '
      'updated_at, zone, building, floor';

  bool get hasImage => imageUrl != null;
  bool get hasModel => modelUrl != null;

  String get zoneLabel => PlaceLabels.zone(zone);
  String get floorLabel => PlaceLabels.floor(floor);
  String get categoryLabel => PlaceLabels.category(category);
  String? get buildingLabel => PlaceLabels.building(building);
  IconData get categoryIcon => PlaceLabels.categoryIcon(category);

  /// Ubicación corta para tarjetas: "Edificio principal · Planta baja".
  String get shortLocation {
    final parts = <String>[zoneLabel];
    if (floor != null) parts.add(floorLabel);
    return parts.join(' · ');
  }

  factory Place.fromMap(Map<String, dynamic> map) {
    return Place(
      id: map['id'] as String,
      name: _cleanText(map['name']) ?? 'Lugar sin nombre',
      description: _cleanText(map['description']) ?? '',
      category: _cleanText(map['category']) ?? '',
      qrCode: _cleanText(map['qr_code']) ?? '',
      active: (map['active'] as bool?) ?? true,
      createdAt: _parseDate(map['created_at']),
      updatedAt: _parseDate(map['updated_at'] ?? map['created_at']),
      imageUrl: _cleanText(map['image_url']),
      modelUrl: _cleanText(map['model_url']),
      latitude: _toDouble(map['latitude']),
      longitude: _toDouble(map['longitude']),
      mapX: _toDouble(map['map_x']),
      mapY: _toDouble(map['map_y']),
      createdBy: _cleanText(map['created_by']),
      zone: _cleanText(map['zone']),
      building: _cleanText(map['building']),
      floor: _toInt(map['floor']),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'description': description,
      'category': category,
      'image_url': imageUrl,
      'model_url': modelUrl,
      'latitude': latitude,
      'longitude': longitude,
      'map_x': mapX,
      'map_y': mapY,
      'qr_code': qrCode,
      'active': active,
      'created_by': createdBy,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'zone': zone,
      'building': building,
      'floor': floor,
    };
  }

  static String? _cleanText(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static DateTime _parseDate(Object? value) {
    if (value is DateTime) return value;
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.fromMillisecondsSinceEpoch(0);
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  static double? _toDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static int? _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is Place && other.id == id && other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, updatedAt);
}

/// Etiquetas legibles para el visitante a partir de los valores de la base.
class PlaceLabels {
  PlaceLabels._();

  static const Map<String, String> zones = <String, String>{
    'exterior': 'Zona exterior',
    'edificio_principal': 'Edificio principal',
    'patio_maniobras': 'Patio de maniobras',
  };

  static const Map<int, String> floors = <int, String>{
    0: 'Planta baja',
    1: 'Planta alta',
  };

  static const Map<String, String> categories = <String, String>{
    'academico': 'Aulas',
    'acceso': 'Accesos',
    'administrativo': 'Administrativo',
    'area_comun': 'Áreas comunes',
    'circulacion': 'Pasillos',
    'estacionamiento': 'Estacionamiento',
    'laboratorio': 'Laboratorios',
    'sanitarios': 'Sanitarios',
  };

  static String zone(String? value) => zones[value] ?? 'Campus UPIIT';

  static String floor(int? value) => floors[value] ?? 'Sin nivel asignado';

  static String category(String? value) {
    if (value == null || value.isEmpty) return 'General';
    return categories[value] ?? _humanize(value);
  }

  static String? building(String? value) {
    if (value == null || value.isEmpty) return null;
    if (value == 'principal') return 'Edificio principal';
    return _humanize(value);
  }

  static IconData categoryIcon(String? value) {
    return switch (value) {
      'laboratorio' => Icons.science_outlined,
      'academico' => Icons.school_outlined,
      'acceso' => Icons.door_front_door_outlined,
      'administrativo' => Icons.badge_outlined,
      'area_comun' => Icons.weekend_outlined,
      'circulacion' => Icons.alt_route_rounded,
      'estacionamiento' => Icons.local_parking_rounded,
      'sanitarios' => Icons.wc_rounded,
      _ => Icons.place_outlined,
    };
  }

  static String _humanize(String raw) {
    final text = raw.replaceAll('_', ' ').trim();
    if (text.isEmpty) return raw;
    return text[0].toUpperCase() + text.substring(1);
  }
}
