import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Centraliza la lectura de variables de entorno de la aplicación móvil.
///
/// Nunca almacenes claves privadas (`service_role`) en `.env` ni en el código.
class EnvConfig {
  EnvConfig._();

  static const String _placeholderUrl = 'https://TU_PROYECTO.supabase.co';
  static const String _placeholderKey = 'TU_CLAVE_PUBLICA';
  static const String _defaultRedirectUrl =
      'mx.ipn.upiit.campus://login-callback';

  static bool _loaded = false;

  /// Carga el archivo `.env` incluido en los assets del proyecto.
  static Future<void> load() async {
    if (_loaded) return;
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // Si el archivo no está disponible en entorno de pruebas unitarias,
      // se conserva el respaldo seguro por valores por defecto.
    }
    _loaded = true;
  }

  static String get supabaseUrl {
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['SUPABASE_URL'] ?? '').trim();
  }

  static String get supabasePublishableKey {
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['SUPABASE_PUBLISHABLE_KEY'] ?? '').trim();
  }

  static String get authRedirectUrl {
    if (!dotenv.isInitialized) return _defaultRedirectUrl;
    final raw = (dotenv.env['SUPABASE_AUTH_REDIRECT_URL'] ?? '').trim();
    return raw.isEmpty ? _defaultRedirectUrl : raw;
  }

  /// Devuelve `true` únicamente cuando `.env` contiene credenciales reales
  /// distintas a la plantilla inicial.
  static bool get isBackendConfigured =>
      isUsableBackend(supabaseUrl, supabasePublishableKey);

  /// `https://`, o `http://` solo en la propia máquina (Supabase local de
  /// desarrollo, `tests/sql/supabase_local.sh`); nunca http hacia la red.
  static bool isUsableBackend(String url, String key) {
    if (url.isEmpty || key.isEmpty) return false;
    if (url == _placeholderUrl || key == _placeholderKey) return false;
    if (url.contains('TU_PROYECTO') || key.contains('TU_CLAVE')) return false;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return false;
    return uri.scheme == 'https' ||
        (uri.scheme == 'http' &&
            const {'127.0.0.1', 'localhost', '::1'}.contains(uri.host));
  }
}
