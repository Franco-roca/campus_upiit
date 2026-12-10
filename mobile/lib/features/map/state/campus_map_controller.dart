import 'package:flutter/foundation.dart';

import '../../catalog/models/place.dart';
import '../../catalog/services/places_controller.dart';
import '../data/campus_map_views.dart';
import '../data/place_map_extension.dart';

/// Estado de los datos tal como lo presenta el mapa.
enum MapLoadStatus {
  /// Aún no hay datos.
  loading,

  /// Datos cargados.
  ready,

  /// Falló la última actualización y se muestran los datos anteriores.
  stale,

  /// Falló la carga y no hay datos que mostrar.
  error,
}

/// Estado VISUAL del mapa: vista, lugar seleccionado, visibilidad de marcadores
/// y enfoque.
///
/// Los lugares, su carga, errores, reintentos y la actualización en tiempo real
/// pertenecen al [PlacesController] compartido de Sprint 2 (la misma instancia
/// que usan Explorar y Perfil). Este controlador solo lo escucha: nunca lo crea,
/// reinicia ni libera.
class CampusMapController extends ChangeNotifier {
  CampusMapController({
    required this.places,
    required this.isDemo,
    String initialViewId = CampusMapViews.generalId,
  }) : _viewId = CampusMapViews.byId(initialViewId) == null
            ? CampusMapViews.generalId
            : initialViewId {
    places.addListener(_onPlacesChanged);
  }

  /// Fuente única de lugares (compartida; no se libera aquí).
  final PlacesController places;

  /// `true` sin `.env` real (catálogo local de Sprint 2 + coordenadas locales).
  final bool isDemo;

  String _viewId;
  String? _selectedPlaceId;
  bool _markersVisible = true;
  int _focusToken = 0;
  String? _focusPlaceId;
  bool _disposed = false;

  CampusMapView get view => CampusMapViews.byId(_viewId)!;

  /// Solo afecta a la presentación: no cambia datos, coordenadas ni posiciones.
  bool get markersVisible => _markersVisible;

  /// Cambia cada vez que se pide enfocar un lugar (lo consume el visor).
  int get focusToken => _focusToken;
  String? get focusPlaceId => _focusPlaceId;

  String? get errorMessage => places.errorMessage;

  MapLoadStatus get status {
    final hayDatos = places.places.isNotEmpty;
    if (places.errorMessage != null) {
      return hayDatos ? MapLoadStatus.stale : MapLoadStatus.error;
    }
    if (!places.hasLoaded || (places.isLoading && !hayDatos)) {
      return MapLoadStatus.loading;
    }
    return MapLoadStatus.ready;
  }

  /// Lugares activos de la vista actual (ninguno en el mapa general).
  List<Place> get placesInView => placesForView(places.places, view);

  /// Lugares de la vista actual con coordenadas válidas: se dibujan.
  List<Place> get placedInView => placesInView
      .where((place) => place.hasValidMapPosition)
      .toList(growable: false);

  /// Lugares de la vista actual sin coordenadas válidas: se listan aparte.
  List<Place> get unplacedInView => placesInView
      .where((place) => !place.hasValidMapPosition)
      .toList(growable: false);

  /// Lugares activos cuya zona/planta no corresponde a ningún plano.
  List<Place> get placesWithoutPlan => places.places
      .where((place) => place.active && place.mapView == null)
      .toList(growable: false);

  Place? get selectedPlace {
    final id = _selectedPlaceId;
    return id == null ? null : places.findById(id);
  }

  /// Reintento delegado al controlador compartido.
  Future<void> retry() => places.refresh();

  void selectView(String viewId) {
    if (viewId == _viewId || CampusMapViews.byId(viewId) == null) return;
    _viewId = viewId;
    final selected = selectedPlace;
    if (selected != null && !view.showsPlace(selected.zone, selected.floor)) {
      _selectedPlaceId = null;
    }
    _notify();
  }

  void selectPlace(Place? place) {
    final id = place?.id;
    if (id == _selectedPlaceId) return;
    _selectedPlaceId = id;
    _notify();
  }

  void toggleMarkers() {
    _markersVisible = !_markersVisible;
    _notify();
  }

  /// Abre el plano del lugar, lo selecciona, muestra los marcadores y pide al
  /// visor que lo enfoque. Devuelve `false` si el lugar no puede ubicarse.
  bool focusOn(Place place) {
    final destino = place.mapView;
    if (destino == null || !place.hasValidMapPosition) return false;
    _viewId = destino.id;
    _selectedPlaceId = place.id;
    _markersVisible = true;
    _focusPlaceId = place.id;
    _focusToken++;
    _notify();
    return true;
  }

  void _onPlacesChanged() {
    // Si el lugar seleccionado desaparece (p. ej. se desactivó), se deselecciona.
    final id = _selectedPlaceId;
    if (id != null && places.findById(id) == null && places.hasLoaded) {
      _selectedPlaceId = null;
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    places.removeListener(_onPlacesChanged);
    super.dispose();
  }
}
