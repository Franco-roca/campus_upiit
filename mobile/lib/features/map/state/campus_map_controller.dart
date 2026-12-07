import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/campus_map_views.dart';
import '../data/map_place.dart';
import '../data/map_places_source.dart';

enum MapLoadStatus { loading, ready, error }

/// Estado del mapa: vista seleccionada, lugares cargados y lugar seleccionado.
///
/// No registra visitas ni guarda favoritos: esas acciones pertenecen a la ficha
/// compartida y a los módulos de Franco y Sprint 2.
class CampusMapController extends ChangeNotifier {
  CampusMapController({
    required this.source,
    String initialViewId = CampusMapViews.generalId,
  }) : _viewId = CampusMapViews.byId(initialViewId) == null
            ? CampusMapViews.generalId
            : initialViewId;

  /// Fuente de lugares (demostración o Supabase).
  final MapPlacesSource source;
  String _viewId;
  MapLoadStatus _status = MapLoadStatus.loading;
  String? _errorMessage;
  List<MapPlace> _places = const <MapPlace>[];
  String? _selectedPlaceId;
  bool _markersVisible = true;
  bool _disposed = false;

  bool get isDemo => source.isDemo;
  MapLoadStatus get status => _status;
  String? get errorMessage => _errorMessage;
  List<MapPlace> get places => _places;

  /// Solo afecta a la presentación: no cambia datos, coordenadas ni posiciones.
  bool get markersVisible => _markersVisible;

  CampusMapView get view => CampusMapViews.byId(_viewId)!;

  /// Lugares activos de la vista actual (ninguno en el mapa general).
  List<MapPlace> get placesInView => view.navigationOnly
      ? const <MapPlace>[]
      : _places
          .where((place) => view.showsPlace(place.zone, place.floor))
          .toList(growable: false);

  /// Lugares de la vista actual con coordenadas válidas: se dibujan.
  List<MapPlace> get placedInView => placesInView
      .where((place) => place.hasValidPosition)
      .toList(growable: false);

  /// Lugares de la vista actual sin coordenadas válidas: se listan aparte.
  List<MapPlace> get unplacedInView => placesInView
      .where((place) => !place.hasValidPosition)
      .toList(growable: false);

  /// Lugares activos cuya zona/planta no corresponde a ningún plano.
  List<MapPlace> get placesWithoutPlan => _places
      .where((place) => CampusMapViews.forPlace(place.zone, place.floor) == null)
      .toList(growable: false);

  MapPlace? get selectedPlace {
    for (final place in _places) {
      if (place.id == _selectedPlaceId) return place;
    }
    return null;
  }

  Future<void> load() async {
    _status = MapLoadStatus.loading;
    _errorMessage = null;
    _notify();
    try {
      final loaded = await source.loadActivePlaces();
      // Defensa adicional: el mapa nunca muestra lugares inactivos.
      _places = loaded.where((place) => place.active).toList(growable: false);
      _status = MapLoadStatus.ready;
      if (selectedPlace == null) _selectedPlaceId = null;
    } on PostgrestException catch (error) {
      _fail(
        error.code == '42501'
            ? 'No tienes permisos para consultar los lugares del campus.'
            : 'No se pudieron cargar los lugares desde Supabase.',
      );
    } catch (_) {
      _fail('Error de conexión al consultar los lugares del campus.');
    } finally {
      _notify();
    }
  }

  /// Nunca se sustituyen los datos por los locales: se vacía la lista y se
  /// muestra el error con opción de reintentar.
  void _fail(String message) {
    _places = const <MapPlace>[];
    _selectedPlaceId = null;
    _status = MapLoadStatus.error;
    _errorMessage = message;
  }

  void selectView(String viewId) {
    if (viewId == _viewId || CampusMapViews.byId(viewId) == null) return;
    _viewId = viewId;
    final selected = selectedPlace;
    if (selected != null && !view.showsPlace(selected.zone, selected.floor)) {
      _selectedPlaceId = null;
    }
    _notify();
  }

  void toggleMarkers() {
    _markersVisible = !_markersVisible;
    _notify();
  }

  void selectPlace(MapPlace? place) {
    final id = place?.id;
    if (id == _selectedPlaceId) return;
    _selectedPlaceId = id;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
