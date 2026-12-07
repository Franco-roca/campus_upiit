import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_initializer.dart';
import '../data/local_seed_places.dart';
import '../models/place.dart';
import '../models/place_filter.dart';

/// Error legible para el visitante al guardar o quitar un favorito.
class FavoriteFailure implements Exception {
  const FavoriteFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Estado compartido del catálogo de instalaciones y de los favoritos.
///
/// - Consulta `public.places` (solo activos, orden alfabético).
/// - Consulta, agrega y elimina registros de `public.favorites`.
/// - Escucha `campus-places-changes` (Realtime) y refresca el catálogo.
/// - Mientras `.env` tenga valores de plantilla, trabaja con la copia local de
///   `supabase/seed.sql` y guarda favoritos en memoria.
///
/// Una sola instancia se comparte entre `Explorar`, el detalle de cada lugar y
/// `Tú -> Lugares guardados`, por lo que el estado de favoritos siempre coincide.
class PlacesController extends ChangeNotifier {
  PlacesController({
    SupabaseClient? client,
    List<Place> Function()? localSeed,
    @visibleForTesting
    Future<List<Map<String, dynamic>>> Function()? placesQuery,
  }) : _clientOverride = client,
       _localSeed = localSeed ?? buildLocalSeedPlaces,
       _queryOverride = placesQuery;

  final SupabaseClient? _clientOverride;
  final List<Place> Function() _localSeed;

  /// Solo pruebas: sustituye la consulta remota de `public.places` (modo
  /// conectado simulado, sin Supabase). Nunca usa la copia local.
  final Future<List<Map<String, dynamic>>> Function()? _queryOverride;

  /// Aumenta al cerrar sesión: una consulta iniciada antes no puede restaurar
  /// lugares ni favoritos de la sesión anterior.
  int _session = 0;

  List<Place> _places = <Place>[];
  bool _loading = false;
  bool _loadedOnce = false;
  String? _errorMessage;
  PlaceFilter _filter = PlaceFilter.none;

  // Favoritos: ids para consulta rápida + orden (más reciente primero).
  final Set<String> _favoriteIds = <String>{};
  List<String> _favoriteOrder = <String>[];
  final Map<String, Place> _favoritePlaces = <String, Place>{};
  bool _favoritesLoading = false;
  String? _favoritesError;
  final Set<String> _pendingFavoriteIds = <String>{};

  RealtimeChannel? _placesChannel;
  Timer? _realtimeDebounce;
  bool _disposed = false;

  // ---------------------------------------------------------------------------
  // Lectura de estado
  // ---------------------------------------------------------------------------

  bool get _online => _clientOverride != null || SupabaseInitializer.isReady;
  SupabaseClient get _client => _clientOverride ?? SupabaseInitializer.client;

  List<Place> get places => List<Place>.unmodifiable(_places);
  bool get isLoading => _loading;
  bool get hasLoaded => _loadedOnce;
  String? get errorMessage => _errorMessage;
  PlaceFilter get filter => _filter;

  /// Lugares activos que cumplen la búsqueda y los filtros actuales.
  List<Place> get visiblePlaces => _filter.apply(_places);

  /// Categorías presentes en el catálogo (para ofrecer solo opciones útiles).
  List<String> get availableCategories {
    final values =
        _places
            .map((p) => p.category)
            .where((c) => c.isNotEmpty)
            .toSet()
            .toList()
          ..sort(
            (a, b) =>
                PlaceLabels.category(a).compareTo(PlaceLabels.category(b)),
          );
    return values;
  }

  bool isFavorite(String placeId) => _favoriteIds.contains(placeId);
  bool isFavoritePending(String placeId) =>
      _pendingFavoriteIds.contains(placeId);
  bool get isFavoritesLoading => _favoritesLoading;
  String? get favoritesError => _favoritesError;

  /// Lugares guardados, del más reciente al más antiguo. Excluye los que ya no
  /// están activos (si un administrador desactiva uno deja de mostrarse).
  List<Place> get favoritePlaces {
    final result = <Place>[];
    for (final id in _favoriteOrder) {
      final place = findById(id) ?? _favoritePlaces[id];
      if (place != null && place.active) result.add(place);
    }
    return List<Place>.unmodifiable(result);
  }

  Place? findById(String id) {
    for (final place in _places) {
      if (place.id == id) return place;
    }
    return null;
  }

  Place? findByQrCode(String qrCode) {
    final clean = qrCode.trim();
    for (final place in _places) {
      if (place.qrCode == clean) return place;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Ciclo de vida de la sesión
  // ---------------------------------------------------------------------------

  /// Carga catálogo y favoritos, y activa la escucha en tiempo real.
  Future<void> startForAuthenticatedSession() async {
    await Future.wait(<Future<void>>[refresh(), loadFavorites()]);
    _subscribeRealtime();
  }

  /// Cancela Realtime y limpia la caché al cerrar sesión.
  Future<void> stopAndClear() async {
    _realtimeDebounce?.cancel();
    final channel = _placesChannel;
    _placesChannel = null;
    if (channel != null && _online) {
      try {
        await _client.removeChannel(channel);
      } catch (_) {}
    }

    _session++;
    _places = <Place>[];
    _loading = false;
    _loadedOnce = false;
    _errorMessage = null;
    _filter = PlaceFilter.none;
    _clearFavorites();
    _notify();
  }

  // ---------------------------------------------------------------------------
  // Catálogo
  // ---------------------------------------------------------------------------

  Future<void> refresh({bool silent = false}) async {
    final session = _session;
    if (!silent) {
      _loading = true;
      _errorMessage = null;
      _notify();
    }

    try {
      if (!_online && _queryOverride == null) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        if (session != _session) return;
        if (_places.isEmpty) {
          _places = _sorted(_localSeed().where((p) => p.active));
        }
        _errorMessage = null;
        return;
      }

      final rows = _queryOverride != null
          ? await _queryOverride()
          : await _client
                .from('places')
                .select(Place.selectColumns)
                .eq('active', true)
                .order('name', ascending: true);
      if (session != _session) return;

      _places = _sorted(
        (rows as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(Place.fromMap)
            .where((p) => p.active),
      );
      _errorMessage = null;
    } catch (_) {
      if (session != _session) return;
      // También en actualizaciones silenciosas: se conserva la última lista
      // real, pero los consumidores saben que podría estar desactualizada.
      _errorMessage = 'No se pudo cargar la lista de instalaciones. Revisa tu conexión e inténtalo de nuevo.';
    } finally {
      // Respuesta de una sesión ya cerrada: no toca el estado actual.
      if (session == _session) {
        _loading = false;
        _loadedOnce = true;
        _notify();
      }
    }
  }

  void setQuery(String value) {
    if (value == _filter.query) return;
    _filter = _filter.copyWith(query: value);
    _notify();
  }

  void setZone(String? zone) {
    _filter = _filter.copyWith(zone: () => zone);
    _notify();
  }

  void setFloor(int? floor) {
    _filter = _filter.copyWith(floor: () => floor);
    _notify();
  }

  void setCategory(String? category) {
    _filter = _filter.copyWith(category: () => category);
    _notify();
  }

  void clearFilters() {
    _filter = _filter.clearSelections();
    _notify();
  }

  void resetFilter() {
    _filter = PlaceFilter.none;
    _notify();
  }

  // ---------------------------------------------------------------------------
  // Favoritos
  // ---------------------------------------------------------------------------

  Future<void> loadFavorites() async {
    if (!_online) {
      // En modo local los favoritos viven en memoria durante la sesión.
      _favoritesError = null;
      _notify();
      return;
    }

    final session = _session;
    _favoritesLoading = true;
    _favoritesError = null;
    _notify();

    try {
      final rows = await _client
          .from('favorites')
          .select('place_id, created_at, places(${Place.selectColumns})')
          .order('created_at', ascending: false);
      if (session != _session) return;

      final ids = <String>[];
      final placesById = <String, Place>{};
      for (final row
          in (rows as List<dynamic>).whereType<Map<String, dynamic>>()) {
        final placeId = row['place_id'] as String?;
        final nested = row['places'];
        // Si el lugar fue desactivado, la relación llega vacía: se omite.
        if (placeId == null || nested is! Map<String, dynamic>) continue;
        final place = Place.fromMap(nested);
        if (!place.active) continue;
        ids.add(placeId);
        placesById[placeId] = place;
      }

      _favoriteOrder = ids;
      _favoriteIds
        ..clear()
        ..addAll(ids);
      _favoritePlaces
        ..clear()
        ..addAll(placesById);
    } catch (_) {
      if (session != _session) return;
      _favoritesError = 'No se pudieron cargar tus lugares guardados. Desliza hacia abajo para reintentar.';
    } finally {
      if (session == _session) {
        _favoritesLoading = false;
        _notify();
      }
    }
  }

  /// Agrega o quita un lugar de favoritos con actualización inmediata en la
  /// interfaz. Si el servidor rechaza el cambio, se revierte y se lanza
  /// [FavoriteFailure] con un mensaje legible.
  Future<void> toggleFavorite(Place place) async {
    if (_pendingFavoriteIds.contains(place.id)) return;
    final session = _session;
    final willSave = !_favoriteIds.contains(place.id);

    _pendingFavoriteIds.add(place.id);
    _applyFavoriteLocally(place, saved: willSave);
    _notify();

    try {
      if (_online) {
        final userId = _client.auth.currentUser?.id;
        if (userId == null) {
          throw const FavoriteFailure(
            'Tu sesión expiró. Inicia sesión de nuevo.',
          );
        }

        if (willSave) {
          try {
            await _client.from('favorites').insert(<String, dynamic>{
              'user_id': userId,
              'place_id': place.id,
            });
          } on PostgrestException catch (error) {
            // 23505 = ya existía (p. ej. guardado desde otro dispositivo).
            if (error.code != '23505') rethrow;
          }
        } else {
          await _client
              .from('favorites')
              .delete()
              .eq('user_id', userId)
              .eq('place_id', place.id);
        }
      }
    } catch (error) {
      // Tras cerrar sesión no se revierte: no debe reaparecer un favorito ajeno.
      if (session == _session) _applyFavoriteLocally(place, saved: !willSave);
      if (error is FavoriteFailure) rethrow;
      throw FavoriteFailure(
        willSave ? 'No se pudo guardar este lugar. Inténtalo de nuevo.' : 'No se pudo quitar este lugar de tus guardados. Inténtalo de nuevo.',
      );
    } finally {
      _pendingFavoriteIds.remove(place.id);
      _notify();
    }
  }

  void _applyFavoriteLocally(Place place, {required bool saved}) {
    if (saved) {
      _favoriteIds.add(place.id);
      _favoritePlaces[place.id] = place;
      _favoriteOrder = <String>[
        place.id,
        ..._favoriteOrder.where((id) => id != place.id),
      ];
    } else {
      _favoriteIds.remove(place.id);
      _favoritePlaces.remove(place.id);
      _favoriteOrder = _favoriteOrder.where((id) => id != place.id).toList();
    }
  }

  void _clearFavorites() {
    _favoriteIds.clear();
    _favoriteOrder = <String>[];
    _favoritePlaces.clear();
    _pendingFavoriteIds.clear();
    _favoritesError = null;
    _favoritesLoading = false;
  }

  // ---------------------------------------------------------------------------
  // Tiempo real
  // ---------------------------------------------------------------------------

  void _subscribeRealtime() {
    if (!_online || _placesChannel != null) return;

    _placesChannel = _client
        .channel('campus-places-changes')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'places',
          callback: (_) => _scheduleRealtimeRefresh(),
        )
        .subscribe();
  }

  /// Agrupa varios cambios seguidos (p. ej. al editar varios lugares desde el
  /// panel web) en una sola consulta. Se reconsulta en lugar de aplicar el
  /// payload porque, al desactivar un lugar, el visitante deja de tener
  /// permiso de leerlo y solo una nueva consulta refleja el estado correcto.
  void _scheduleRealtimeRefresh() {
    _realtimeDebounce?.cancel();
    _realtimeDebounce = Timer(const Duration(milliseconds: 400), () async {
      await refresh(silent: true);
      await loadFavorites();
    });
  }

  // ---------------------------------------------------------------------------
  // Utilidades
  // ---------------------------------------------------------------------------

  static List<Place> _sorted(Iterable<Place> input) {
    final list = input.toList()
      ..sort(
        (a, b) =>
            PlaceFilter.normalize(a.name)
                .compareTo(PlaceFilter.normalize(b.name)),
      );
    return list;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _realtimeDebounce?.cancel();
    super.dispose();
  }
}
