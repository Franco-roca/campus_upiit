import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Centraliza la lectura de variables de entorno del Panel Web Administrativo.
///
/// Prioriza `--dart-define` (ideal para despliegues en producción) y toma como
/// respaldo el archivo `.env` incluido en assets.
/// Nunca almacenes claves privadas (`service_role`) en `.env` ni en el cliente.
class EnvConfig {
  EnvConfig._();

  static const String _defineUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _defineKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const String _defineRedirect = String.fromEnvironment(
    'SUPABASE_AUTH_REDIRECT_URL',
  );

  static const String _placeholderUrl = 'https://TU_PROYECTO.supabase.co';
  static const String _placeholderKey = 'TU_CLAVE_PUBLICA';

  static bool _loaded = false;

  /// Carga el archivo `.env` incluido en los assets del proyecto.
  static Future<void> load() async {
    if (_loaded) return;
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // Si el archivo no está disponible (por ejemplo, en pruebas unitarias),
      // se conserva el respaldo seguro por valores por defecto / dart-define.
    }
    _loaded = true;
  }

  static String get supabaseUrl {
    if (_defineUrl.trim().isNotEmpty) return _defineUrl.trim();
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['SUPABASE_URL'] ?? '').trim();
  }

  static String get supabasePublishableKey {
    if (_defineKey.trim().isNotEmpty) return _defineKey.trim();
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['SUPABASE_PUBLISHABLE_KEY'] ?? '').trim();
  }

  static String get authRedirectUrl {
    if (_defineRedirect.trim().isNotEmpty) return _defineRedirect.trim();
    if (dotenv.isInitialized) {
      final raw = (dotenv.env['SUPABASE_AUTH_REDIRECT_URL'] ?? '').trim();
      if (raw.isNotEmpty) return raw;
    }
    return '${Uri.base.origin}/';
  }

  /// Devuelve `true` únicamente cuando existen credenciales reales distintas
  /// a la plantilla inicial.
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
