import 'package:supabase_flutter/supabase_flutter.dart';

/// Excepción controlada con mensajes legibles para el usuario final.
///
/// Jamás expone tokens, claves ni trazas internas de base de datos.
class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;

  static AuthFailure fromError(Object error) {
    if (error is AuthFailure) return error;

    final rawType = error.runtimeType.toString();
    final rawText = error.toString().toLowerCase();
    if (rawType.contains('SocketException') ||
        rawType.contains('ClientException') ||
        rawText.contains('failed host lookup') ||
        rawText.contains('network is unreachable')) {
      return const AuthFailure(
        'Sin conexión a internet. Verifica tu red e inténtalo de nuevo.',
      );
    }

    if (error is PostgrestException) {
      if (error.code == '42501') {
        return const AuthFailure(
          'No cuentas con permisos para realizar esta acción.',
        );
      }
      return const AuthFailure(
        'No fue posible obtener la información de tu cuenta. Intenta más tarde.',
      );
    }

    if (error is AuthException) {
      final lower = error.message.toLowerCase();
      final code = (error.code ?? '').toLowerCase();

      if (lower.contains('invalid login credentials') ||
          code == 'invalid_credentials') {
        return const AuthFailure(
          'El correo electrónico o la contraseña no coinciden.',
        );
      }
      if (lower.contains('email not confirmed') ||
          code == 'email_not_confirmed') {
        return const AuthFailure(
          'Confirma tu dirección de correo electrónico antes de iniciar sesión.',
        );
      }
      if (lower.contains('user already registered') ||
          code == 'user_already_exists') {
        return const AuthFailure(
          'Ya existe una cuenta asociada a este correo electrónico.',
        );
      }
      if (lower.contains('rate limit') ||
          code == 'over_email_send_rate_limit' ||
          error.statusCode == '429') {
        return const AuthFailure(
          'Se alcanzó el límite temporal de envíos de correo. Espera unos minutos.',
        );
      }
      if (lower.contains('password should be at least') ||
          code == 'weak_password') {
        return const AuthFailure(
          'La contraseña debe tener al menos 6 caracteres.',
        );
      }
      if (lower.contains('network') || lower.contains('socket')) {
        return const AuthFailure(
          'No fue posible conectar con el servidor. Revisa tu conexión.',
        );
      }

      return const AuthFailure(
        'No se pudo completar la solicitud de acceso. Verifica tus datos.',
      );
    }

    return const AuthFailure(
      'Ocurrió un inconveniente inesperado. Vuelve a intentarlo.',
    );
  }
}
