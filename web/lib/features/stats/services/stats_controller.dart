import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_initializer.dart';
import '../../places/models/campus_place.dart';

class PlaceVisitStat {
  const PlaceVisitStat({
    required this.placeId,
    required this.placeName,
    required this.zone,
    required this.count,
  });

  final String placeId;
  final String placeName;
  final String? zone;
  final int count;
}

/// Controlador de estadísticas de visitas (`public.visits`), preparado para
/// la integración completa del Sprint 3 (QR, Mapa y AR).
class StatsController extends ChangeNotifier {
  bool _loading = false;
  String? _errorMessage;
  int _totalVisits = 0;
  Map<String, int> _visitsByMethod = <String, int>{};
  Map<String, int> _visitsByZone = <String, int>{};
  List<PlaceVisitStat> _topPlaces = <PlaceVisitStat>[];

  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;
  int get totalVisits => _totalVisits;
  Map<String, int> get visitsByMethod =>
      Map<String, int>.unmodifiable(_visitsByMethod);
  Map<String, int> get visitsByZone =>
      Map<String, int>.unmodifiable(_visitsByZone);
  List<PlaceVisitStat> get topPlaces =>
      List<PlaceVisitStat>.unmodifiable(_topPlaces);

  Future<void> refresh() async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (!SupabaseInitializer.isReady) {
        _totalVisits = 0;
        _visitsByMethod = <String, int>{};
        _visitsByZone = <String, int>{};
        _topPlaces = <PlaceVisitStat>[];
        return;
      }

      final rows = await SupabaseInitializer.client
          .from('visits')
          .select('''
            id,
            place_id,
            method,
            visited_at,
            places ( id, name, zone )
          ''')
          .order('visited_at', ascending: false)
          .limit(2000);

      final list = (rows as List<dynamic>).whereType<Map<String, dynamic>>();
      final byMethod = <String, int>{'qr': 0, 'map': 0, 'ar': 0};
      final byZone = <String, int>{};
      final byPlaceCount = <String, int>{};
      final placeNames = <String, String>{};
      final placeZones = <String, String?>{};
      var total = 0;

      for (final row in list) {
        total++;
        final method = (row['method'] as String?) ?? 'qr';
        byMethod[method] = (byMethod[method] ?? 0) + 1;

        final placeId = (row['place_id'] as String?) ?? '';
        final placeMap = row['places'] is Map<String, dynamic>
            ? row['places'] as Map<String, dynamic>
            : null;
        final placeName =
            (placeMap?['name'] as String?) ?? 'Lugar registrado';
        final zone = placeMap?['zone'] as String?;
        final zoneLabel = CampusPlace.zoneLabel(zone);
        byZone[zoneLabel] = (byZone[zoneLabel] ?? 0) + 1;

        if (placeId.isNotEmpty) {
          byPlaceCount[placeId] = (byPlaceCount[placeId] ?? 0) + 1;
          placeNames[placeId] = placeName;
          placeZones[placeId] = zone;
        }
      }

      final sortedPlaces = byPlaceCount.entries
          .map(
            (e) => PlaceVisitStat(
              placeId: e.key,
              placeName: placeNames[e.key] ?? 'Lugar',
              zone: placeZones[e.key],
              count: e.value,
            ),
          )
          .toList()
        ..sort((a, b) => b.count.compareTo(a.count));

      _totalVisits = total;
      _visitsByMethod = byMethod;
      _visitsByZone = byZone;
      _topPlaces = sortedPlaces.take(10).toList();
      _errorMessage = null;
    } on PostgrestException catch (error) {
      _errorMessage = error.code == '42501'
          ? 'Permisos insuficientes para consultar las estadísticas.'
          : 'No se pudieron consultar los registros de visitas.';
    } catch (_) {
      _errorMessage = 'Error de conexión al consultar estadísticas.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void clear() {
    _totalVisits = 0;
    _visitsByMethod = <String, int>{};
    _visitsByZone = <String, int>{};
    _topPlaces = <PlaceVisitStat>[];
    _errorMessage = null;
    notifyListeners();
  }
}
