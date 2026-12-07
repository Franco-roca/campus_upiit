import 'package:supabase_flutter/supabase_flutter.dart';

/// Excepción controlada con mensajes seguros y legibles para el panel web.
/// Nunca expone tokens, llaves ni trazas internas de PostgreSQL.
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
        rawText.contains('failed to fetch') ||
        rawText.contains('network is unreachable')) {
      return const AuthFailure(
        'Sin conexión con el servidor. Verifica tu red e inténtalo de nuevo.',
      );
    }

    if (error is PostgrestException) {
      if (error.code == '42501') {
        return const AuthFailure(
          'Permisos insuficientes: se requiere una cuenta administrativa activa.',
        );
      }
      if (error.code == '42883' || error.code == 'PGRST202') {
        return const AuthFailure(
          'La función administrativa solicitada aún no está instalada en Supabase.',
        );
      }
      return const AuthFailure(
        'No fue posible completar la operación en la base de datos.',
      );
    }

    if (error is AuthException) {
      final lower = error.message.toLowerCase();
      final code = (error.code ?? '').toLowerCase();

      if (lower.contains('invalid login credentials') ||
          code == 'invalid_credentials') {
        return const AuthFailure(
          'Correo electrónico o contraseña incorrectos.',
        );
      }
      if (lower.contains('email not confirmed') ||
          code == 'email_not_confirmed') {
        return const AuthFailure(
          'Confirma tu correo electrónico antes de iniciar sesión.',
        );
      }
      if (lower.contains('invalid totp') ||
          lower.contains('mfa') && lower.contains('invalid') ||
          code == 'mfa_verification_failed') {
        return const AuthFailure(
          'El código de verificación 2FA es incorrecto o ya expiró.',
        );
      }
      if (lower.contains('aal2') || code == 'insufficient_aal') {
        return const AuthFailure(
          'Se requiere verificar el segundo factor (2FA) para realizar esta acción.',
        );
      }
      if (lower.contains('rate limit') ||
          code == 'over_email_send_rate_limit' ||
          error.statusCode == '429') {
        return const AuthFailure(
          'Demasiados intentos en poco tiempo. Espera unos minutos antes de reintentar.',
        );
      }
      if (lower.contains('password should be at least') ||
          code == 'weak_password') {
        return const AuthFailure(
          'La contraseña no cumple con los requisitos mínimos de seguridad.',
        );
      }

      return const AuthFailure(
        'No se pudo completar la autenticación. Verifica tus datos.',
      );
    }

    return const AuthFailure(
      'Ocurrió un error inesperado. Intenta de nuevo.',
    );
  }
}
