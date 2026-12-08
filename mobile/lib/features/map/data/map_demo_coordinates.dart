import '../../catalog/data/local_seed_places.dart';
import '../../catalog/models/place.dart';
import 'campus_map_views.dart';

/// Catálogo local de Sprint 2 con las coordenadas definitivas v1 del mapa.
///
/// Se pasa como `localSeed` a [PlacesController], que solo lo usa mientras
/// `.env` no tenga llaves reales (modo demostración). Con Supabase configurado
/// las coordenadas vienen exclusivamente de `public.places`.
List<Place> buildDemoPlacesWithMapCoordinates() =>
    withDemoMapCoordinates(buildLocalSeedPlaces());

/// Asigna `map_x`/`map_y` a [places] por `qr_code`, sin crear lugares ni tocar
/// ningún otro campo (ids, nombres, categorías y descripciones de Sprint 2).
///
/// Las coordenadas son las de `maps/data/map_coordinates.json`, copiadas en
/// [CampusMapViews.fallbackCoordinates] por `scripts/sincronizar-mapa-flutter.mjs`.
/// Falla si un `qr_code` está repetido o si alguna coordenada no tiene lugar.
List<Place> withDemoMapCoordinates(
  List<Place> places, {
  Map<String, List<double>> coordinates = CampusMapViews.fallbackCoordinates,
}) {
  final porQr = <String, Place>{};
  for (final place in places) {
    if (porQr.containsKey(place.qrCode)) {
      throw StateError('qr_code duplicado en el catálogo local: ${place.qrCode}');
    }
    porQr[place.qrCode] = place;
  }
  for (final qr in coordinates.keys) {
    if (!porQr.containsKey(qr)) {
      throw StateError('La coordenada de "$qr" no tiene lugar en el catálogo local.');
    }
  }
  return <Place>[
    for (final place in places) _conCoordenadas(place, coordinates[place.qrCode]),
  ];
}

Place _conCoordenadas(Place p, List<double>? xy) {
  if (xy == null) return p;
  return Place(
    id: p.id,
    name: p.name,
    description: p.description,
    category: p.category,
    qrCode: p.qrCode,
    active: p.active,
    createdAt: p.createdAt,
    updatedAt: p.updatedAt,
    imageUrl: p.imageUrl,
    modelUrl: p.modelUrl,
    latitude: p.latitude,
    longitude: p.longitude,
    mapX: xy[0],
    mapY: xy[1],
    createdBy: p.createdBy,
    zone: p.zone,
    building: p.building,
    floor: p.floor,
  );
}
