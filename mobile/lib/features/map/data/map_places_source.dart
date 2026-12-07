import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_initializer.dart';
import 'campus_map_demo_places.dart';
import 'map_place.dart';

/// Interfaz mínima de lectura de lugares para el mapa.
///
/// No es un catálogo: solo entrega los lugares activos con zona, planta y
/// coordenadas. Está pensada para sustituirse por el repositorio compartido de
/// lugares que se acuerde con Sprint 2.
abstract class MapPlacesSource {
  const MapPlacesSource();

  /// Elige la fuente según el entorno, sin mezclarlas nunca:
  /// - sin `.env` real (`SupabaseInitializer.isReady == false`): datos de demostración;
  /// - con Supabase configurado: consulta real. Si falla, el error se muestra y
  ///   no se recurre a los datos locales.
  factory MapPlacesSource.forCurrentEnvironment() {
    if (SupabaseInitializer.isReady) {
      return SupabaseMapPlacesSource(SupabaseInitializer.client);
    }
    return const DemoMapPlacesSource();
  }

  /// `true` cuando los datos son de demostración (locales).
  bool get isDemo;

  /// Lugares activos. Puede lanzar excepciones: quien llama muestra el error.
  Future<List<MapPlace>> loadActivePlaces();
}

/// Modo demostración: los 21 lugares oficiales con las coordenadas definitivas v1.
class DemoMapPlacesSource extends MapPlacesSource {
  const DemoMapPlacesSource();

  @override
  bool get isDemo => true;

  @override
  Future<List<MapPlace>> loadActivePlaces() async =>
      List<MapPlace>.unmodifiable(campusMapDemoPlaces);
}

/// Modo conectado: lugares activos de `public.places` con el cliente compartido.
class SupabaseMapPlacesSource extends MapPlacesSource {
  const SupabaseMapPlacesSource(this._client);

  final SupabaseClient _client;

  static const String columns =
      'id, name, category, qr_code, zone, building, floor, map_x, map_y, active';

  @override
  bool get isDemo => false;

  @override
  Future<List<MapPlace>> loadActivePlaces() async {
    final rows = await _client
        .from('places')
        .select(columns)
        .eq('active', true)
        .order('name', ascending: true);
    return (rows as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(MapPlace.fromMap)
        .toList(growable: false);
  }
}
