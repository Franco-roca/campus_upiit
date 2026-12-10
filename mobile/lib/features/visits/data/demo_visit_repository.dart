import '../../catalog/models/place.dart';
import '../models/visit.dart';
import '../models/visit_registration.dart';
import 'visit_repository.dart';

/// Visitas del modo demostración: solo en memoria, sin red ni Supabase.
///
/// Reproduce las reglas de la futura RPC `register_visit` para poder probar el
/// flujo completo sin backend. Los datos se pierden al cerrar sesión
/// ([clearLocalData]) o al cerrar la aplicación.
class DemoVisitRepository implements VisitRepository {
  DemoVisitRepository({
    required this._currentUserId,
    required this._findPlace,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const Duration dedupWindow = Duration(seconds: 30);
  static const String idPrefix = 'demo-visit-';

  /// Sesión de demostración vigente (p. ej. `authController.profile?.id`).
  final String? Function() _currentUserId;

  /// Catálogo compartido (p. ej. `placesController.findById`).
  final Place? Function(String placeId) _findPlace;
  final DateTime Function() _clock;

  /// Por usuario, en orden de inserción (el más reciente al final).
  final Map<String, List<Visit>> _byUser = <String, List<Visit>>{};
  int _sequence = 0;

  @override
  Future<VisitRegistration> registerVisit({
    required String placeId,
    required VisitMethod method,
  }) async {
    // Sin `await` entre la comprobación y la inserción: dos llamadas
    // simultáneas no pueden crear dos registros.
    final userId = _currentUserId();
    if (userId == null) {
      return const VisitRegistrationFailed(
        VisitFailure(VisitFailureReason.notAuthenticated),
      );
    }
    final place = _findPlace(placeId);
    if (place == null || !place.active) {
      return const VisitRegistrationFailed(
        VisitFailure(VisitFailureReason.placeUnavailable),
      );
    }

    final now = _clock().toUtc();
    final visits = _byUser.putIfAbsent(userId, () => <Visit>[]);
    for (final previous in visits.reversed) {
      if (previous.placeId == placeId &&
          previous.method == method &&
          now.difference(previous.visitedAt) < dedupWindow) {
        return VisitDuplicate(previous.copyWith(place: () => place));
      }
    }

    _sequence++;
    final visit = Visit(
      id: '$idPrefix${_sequence.toString().padLeft(6, '0')}',
      userId: userId,
      placeId: placeId,
      method: method,
      visitedAt: now,
      place: place,
      isDemo: true,
    );
    visits.add(visit);
    return VisitRegistered(visit);
  }

  @override
  Future<VisitHistoryResult> fetchHistory({int limit = 20, Visit? after}) async {
    final userId = _currentUserId();
    if (userId == null) {
      throw const VisitFailure(VisitFailureReason.notAuthenticated);
    }
    final sorted = [...?_byUser[userId]]..sort(_newestFirst);
    final start = after == null
        ? 0
        : sorted.indexWhere((v) => _newestFirst(v, after) > 0);
    final rest = start < 0 ? const <Visit>[] : sorted.skip(start);
    final page = rest
        .take(limit)
        // Como el `join` del servidor: solo se ve la instalación si sigue visible.
        .map((v) => v.copyWith(place: () => _findPlace(v.placeId)))
        .toList();
    return VisitHistoryResult(page, hasMore: rest.length > page.length);
  }

  @override
  Future<void> clearLocalData() async {
    _byUser.clear();
  }

  /// `visitedAt` desc y, a igual fecha, `id` desc (ids correlativos).
  static int _newestFirst(Visit a, Visit b) {
    final byDate = b.visitedAt.compareTo(a.visitedAt);
    return byDate != 0 ? byDate : b.id.compareTo(a.id);
  }
}
