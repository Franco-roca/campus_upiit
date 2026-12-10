import '../models/visit.dart';
import '../models/visit_registration.dart';

/// Una página del historial, de la visita más reciente a la más antigua.
class VisitHistoryResult {
  const VisitHistoryResult(this.visits, {required this.hasMore});
  final List<Visit> visits;
  final bool hasMore;
}

/// Fuente de visitas del usuario de la sesión actual.
///
/// Ningún método recibe un `userId`: la implementación obtiene la identidad de
/// la sesión (en Supabase, `auth.uid()` dentro de `register_visit` y RLS en
/// `visits_select`). Contrato completo en `features/visits/README.md`.
abstract interface class VisitRepository {
  /// Registra una visita. No lanza por fallos esperados: devuelve
  /// [VisitRegistrationFailed]. Un duplicado dentro de 30 s (mismo usuario,
  /// lugar y método) devuelve [VisitDuplicate] sin crear otro registro.
  Future<VisitRegistration> registerVisit({
    required String placeId,
    required VisitMethod method,
  });

  /// Historial paginado por cursor: [after] es la última visita de la página
  /// anterior (`null` = primera página). Orden `visitedAt` desc, `id` desc.
  /// Lanza [VisitFailure] si no se puede consultar.
  Future<VisitHistoryResult> fetchHistory({int limit = 20, Visit? after});

  /// Borra lo que solo existe en este dispositivo al cerrar sesión. Una
  /// implementación remota nunca borra visitas del servidor aquí.
  Future<void> clearLocalData();
}
