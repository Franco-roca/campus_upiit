import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../catalog/models/place.dart';
import '../models/visit.dart';
import '../models/visit_registration.dart';
import 'visit_repository.dart';

/// Visitas persistidas en Supabase: RPC `register_visit` y `public.visits`
/// bajo RLS. Usa el cliente compartido de la app y nunca `service_role`.
///
/// Cada operación se ancla al usuario que la app considera autenticado al
/// iniciarla ([_currentUserId]): si la sesión del cliente es de otro usuario
/// no se envía nada, y la petición lleva fijado el token de esa sesión, nunca
/// el de una sesión posterior.
class SupabaseVisitRepository implements VisitRepository {
  SupabaseVisitRepository({
    required this._client,
    required this._currentUserId,
    required this._findPlace,
    this.timeout = const Duration(seconds: 15),
  });

  final SupabaseClient _client;
  final String? Function() _currentUserId;

  /// Catálogo compartido (`PlacesController.findById`): sin consultas por visita.
  final Place? Function(String placeId) _findPlace;
  final Duration timeout;

  /// `visited_at` exacto del servidor (microsegundos) de la última fila de cada
  /// página: en web `DateTime` solo guarda milisegundos y el cursor saltaría filas.
  final Map<String, String> _cursorStamps = <String, String>{};

  static const String _columns = 'id, user_id, place_id, method, visited_at';

  @override
  Future<VisitRegistration> registerVisit({
    required String placeId,
    required VisitMethod method,
  }) async {
    final userId = _currentUserId();
    try {
      final token = await _tokenFor(userId);
      // Una sola llamada: un error de red es ambiguo (pudo registrarse) y
      // nunca se reintenta automáticamente.
      final data = await _client
          .rpc(
            'register_visit',
            params: <String, dynamic>{
              'p_place_id': placeId,
              'p_method': method.value,
            },
          )
          .setHeader('Authorization', 'Bearer $token')
          .timeout(timeout);
      return _registration(data, placeId: placeId, method: method, userId: userId!);
    } on Exception catch (error) {
      return VisitRegistrationFailed(failureFrom(error));
    }
  }

  @override
  Future<VisitHistoryResult> fetchHistory({int limit = 20, Visit? after}) async {
    final userId = _currentUserId();
    try {
      final token = await _tokenFor(userId);
      // Solo las visitas propias, también para administradores (RLS les
      // permitiría ver todas).
      var query = _client.from('visits').select(_columns).eq('user_id', userId!);
      if (after != null) {
        final stamp = '"${_cursorStamps[after.id] ?? after.visitedAt.toIso8601String()}"';
        query = query.or(
          'visited_at.lt.$stamp,and(visited_at.eq.$stamp,id.lt.${after.id})',
        );
      }
      final rows = await query
          .order('visited_at', ascending: false)
          .order('id', ascending: false)
          .limit(limit + 1) // la fila extra solo indica si hay más
          .setHeader('Authorization', 'Bearer $token')
          .timeout(timeout);

      final kept = rows.take(limit).toList();
      final visits = <Visit>[];
      for (final row in kept) {
        if (row['user_id'] != userId || _instant(row['visited_at']) == null) {
          throw FormatException('Fila de visita no válida: $row');
        }
        final visit = Visit.fromMap(row);
        visits.add(visit.copyWith(place: () => _findPlace(visit.placeId)));
      }
      if (kept.isNotEmpty) {
        _cursorStamps[visits.last.id] = kept.last['visited_at'] as String;
      }
      return VisitHistoryResult(visits, hasMore: rows.length > limit);
    } on Exception catch (error) {
      throw failureFrom(error);
    }
  }

  /// Nunca borra visitas del servidor: solo el estado de este dispositivo.
  @override
  Future<void> clearLocalData() async => _cursorStamps.clear();

  /// Token de la sesión de [userId]; [VisitFailureReason.notAuthenticated] si
  /// no hay sesión o es de otro usuario.
  Future<String> _tokenFor(String? userId) async {
    var session = _client.auth.currentSession;
    if (userId == null || session == null || session.user.id != userId) {
      throw const VisitFailure(VisitFailureReason.notAuthenticated);
    }
    if (session.isExpired) {
      session = (await _client.auth.refreshSession().timeout(timeout)).session;
      if (session == null || session.user.id != userId) {
        throw const VisitFailure(VisitFailureReason.notAuthenticated);
      }
    }
    return session.accessToken;
  }

  VisitRegistration _registration(
    Object? data, {
    required String placeId,
    required VisitMethod method,
    required String userId,
  }) {
    if (data is! Map) throw FormatException('Respuesta de register_visit: $data');
    final id = data['visit_id'];
    final visitedAt = _instant(data['visited_at']);
    if (id is! String || id.isEmpty || visitedAt == null) {
      throw FormatException('Respuesta de register_visit incompleta: $data');
    }
    final visit = Visit(
      id: id,
      userId: userId,
      placeId: placeId,
      method: method,
      visitedAt: visitedAt, // la fecha del servidor, nunca la del dispositivo
      place: _findPlace(placeId),
    );
    return switch (data['status']) {
      'registered' => VisitRegistered(visit),
      'duplicate' => VisitDuplicate(visit),
      _ => throw FormatException('Estado desconocido: ${data['status']}'),
    };
  }

  /// Instante con zona horaria explícita (`timestamptz`); `null` si no lo es.
  static DateTime? _instant(Object? raw) {
    if (raw is! String || !RegExp(r'(Z|[+-]\d\d(:?\d\d)?)$').hasMatch(raw)) {
      return null;
    }
    return DateTime.tryParse(raw)?.toUtc();
  }

  /// Traduce un error a un motivo estable. Lee `code` (SQLSTATE o `PGRST…`),
  /// no el estado HTTP, y nunca muestra el mensaje SQL al usuario.
  static VisitFailure failureFrom(Object error) => switch (error) {
    VisitFailure() => error,
    PostgrestException(:final code) => VisitFailure(switch (code) {
      '28000' => VisitFailureReason.notAuthenticated,
      '42501' => VisitFailureReason.permissionDenied,
      '22023' => VisitFailureReason.invalidMethod,
      'P0002' => VisitFailureReason.placeUnavailable,
      // JWT ausente, inválido o caducado.
      final c? when c.startsWith('PGRST30') => VisitFailureReason.notAuthenticated,
      // El SDK pone el estado HTTP en `code` cuando un 2xx no trae JSON.
      final c? when RegExp(r'^2\d\d$').hasMatch(c) => VisitFailureReason.invalidResponse,
      // 0A000 (aislamiento no soportado) y cualquier otro: error interno.
      _ => VisitFailureReason.unknown,
    }),
    AuthRetryableFetchException() => const VisitFailure(VisitFailureReason.network),
    AuthException() => const VisitFailure(VisitFailureReason.notAuthenticated),
    FormatException() => const VisitFailure(VisitFailureReason.invalidResponse),
    // ClientException, SocketException, TimeoutException…
    _ => const VisitFailure(VisitFailureReason.network),
  };
}
