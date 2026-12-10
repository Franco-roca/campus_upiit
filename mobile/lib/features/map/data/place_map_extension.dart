import '../../catalog/models/place.dart';
import 'campus_map_views.dart';

/// Funciones del mapa sobre el modelo compartido [Place] (Sprint 2).
///
/// El mapa no tiene un modelo propio de lugares: solo añade aquí la validación
/// de coordenadas y la asociación con los planos.
extension PlaceMapPosition on Place {
  /// `true` si `map_x` y `map_y` existen, son finitas y están en [0, 1].
  bool get hasValidMapPosition => _normalizada(mapX) && _normalizada(mapY);

  /// Plano individual que le corresponde por `zone` y `floor` (null si no
  /// corresponde a ninguno o si el lugar está inactivo).
  CampusMapView? get mapView =>
      active ? CampusMapViews.forPlace(zone, floor) : null;

  /// Se puede ubicar en el mapa: activo, con coordenadas válidas y un plano.
  bool get canShowOnMap => active && hasValidMapPosition && mapView != null;
}

bool _normalizada(double? value) =>
    value != null && value.isFinite && value >= 0 && value <= 1;

/// Lugares activos que pertenecen a [view] (ninguno en el mapa general).
List<Place> placesForView(Iterable<Place> places, CampusMapView view) {
  if (view.navigationOnly) return const <Place>[];
  return places
      .where((place) => place.active && view.showsPlace(place.zone, place.floor))
      .toList(growable: false);
}
