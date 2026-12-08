import 'visit.dart';

/// Resultado de intentar registrar una visita. Solo [VisitRegistered] significa
/// que se creó un registro nuevo.
sealed class VisitRegistration {
  const VisitRegistration();
}

/// Se creó un registro nuevo.
final class VisitRegistered extends VisitRegistration {
  const VisitRegistered(this.visit);
  final Visit visit;
}

/// Ya existía una visita del mismo usuario, lugar y método dentro de la
/// ventana de deduplicación: no se creó otra. [existing] es esa visita.
final class VisitDuplicate extends VisitRegistration {
  const VisitDuplicate(this.existing);
  final Visit existing;
}

/// No se registró nada.
final class VisitRegistrationFailed extends VisitRegistration {
  const VisitRegistrationFailed(this.failure);
  final VisitFailure failure;
}

enum VisitFailureReason {
  /// Sin sesión activa.
  notAuthenticated,

  /// Perfil inactivo o sin permiso (RLS / rol).
  permissionDenied,

  /// La instalación no existe o está inactiva.
  placeUnavailable,

  /// Método fuera de `qr` | `map` | `ar`.
  invalidMethod,

  /// Sin conexión o sin respuesta del servidor. En un registro es ambiguo:
  /// pudo guardarse; no se reintenta automáticamente.
  network,

  /// El servidor respondió con datos incompletos o de tipo inesperado.
  invalidResponse,

  /// Error interno u operación no soportada.
  unknown,
}

/// Error legible de registro o de consulta del historial.
class VisitFailure implements Exception {
  const VisitFailure(this.reason, [String? message])
    : message = message ?? '';

  final VisitFailureReason reason;
  final String message;

  String get userMessage => message.isNotEmpty
      ? message
      : switch (reason) {
          VisitFailureReason.notAuthenticated =>
            'Tu sesión expiró. Inicia sesión de nuevo.',
          VisitFailureReason.permissionDenied =>
            'Tu cuenta no puede registrar visitas.',
          VisitFailureReason.placeUnavailable =>
            'Esta instalación no está disponible.',
          VisitFailureReason.invalidMethod =>
            'Método de registro no permitido.',
          VisitFailureReason.network =>
            'Sin conexión con el servidor. Revisa tu conexión.',
          VisitFailureReason.invalidResponse =>
            'El servidor respondió de forma inesperada. Inténtalo más tarde.',
          VisitFailureReason.unknown =>
            'No se pudo completar la operación. Inténtalo de nuevo.',
        };

  @override
  String toString() => 'VisitFailure(${reason.name}): $userMessage';
}
