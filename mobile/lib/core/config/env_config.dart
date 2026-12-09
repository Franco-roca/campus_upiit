import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Centraliza la lectura de variables de entorno de la aplicación móvil.
///
/// Prioriza `--dart-define` (ideal para despliegues en producción) y toma como
/// respaldo el archivo `.env` incluido en los assets del proyecto.
/// Nunca almacenes claves privadas (`service_role`) en `.env` ni en el código.
class EnvConfig {
  EnvConfig._();

  static const String _defineUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _defineKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );
  static const String _defineRedirect = String.fromEnvironment(
    'SUPABASE_AUTH_REDIRECT_URL',
  );
  static const String _defineWebArBaseUrl = String.fromEnvironment(
    'WEBAR_BASE_URL',
  );

  static const String _placeholderUrl = 'https://TU_PROYECTO.supabase.co';
  static const String _placeholderKey = 'TU_CLAVE_PUBLICA';
  static const String _placeholderWebArUrl = 'https://TU_WEBAR.example.com';
  static const String _defaultRedirectUrl =
      'mx.ipn.upiit.campus://login-callback';

  static const Set<String> _loopbackHosts = <String>{
    '127.0.0.1',
    'localhost',
    '::1',
  };

  static bool _loaded = false;

  /// Carga el archivo `.env` incluido en los assets del proyecto.
  static Future<void> load() async {
    if (_loaded) return;
    try {
      await dotenv.load(fileName: '.env');
    } catch (_) {
      // Si el archivo no está disponible en entorno de pruebas unitarias,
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
    return _defaultRedirectUrl;
  }

  /// URL base del módulo WebAR (Sprint 4), sin valores de desarrollo fijos.
  static String get webArBaseUrl {
    if (_defineWebArBaseUrl.trim().isNotEmpty) {
      return _defineWebArBaseUrl.trim();
    }
    if (!dotenv.isInitialized) return '';
    return (dotenv.env['WEBAR_BASE_URL'] ?? '').trim();
  }

  /// Indica si el host corresponde exclusivamente a direcciones loopback.
  static bool isLoopbackHost(String host) {
    return _loopbackHosts.contains(host.toLowerCase());
  }

  /// Acepta únicamente `https://` o `http://` en direcciones loopback
  /// (`localhost`, `127.0.0.1`, `::1`), sin credenciales embebidas.
  static bool isAllowedEndpointUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return false;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return false;
    }
    return uri.scheme == 'https' ||
        (uri.scheme == 'http' && isLoopbackHost(uri.host));
  }

  /// Devuelve `true` únicamente cuando `.env` o `--dart-define` contiene
  /// credenciales reales distintas a la plantilla inicial.
  static bool get isBackendConfigured =>
      isUsableBackend(supabaseUrl, supabasePublishableKey);

  /// `https://`, o `http://` solo en la propia máquina (Supabase local de
  /// desarrollo, `tests/sql/supabase_local.sh`); nunca http hacia la red.
  static bool isUsableBackend(String url, String key) {
    final cleanUrl = url.trim();
    final cleanKey = key.trim();
    if (cleanUrl.isEmpty || cleanKey.isEmpty) return false;
    if (cleanUrl == _placeholderUrl || cleanKey == _placeholderKey) {
      return false;
    }
    if (cleanUrl.contains('TU_PROYECTO') || cleanKey.contains('TU_CLAVE')) {
      return false;
    }
    return isAllowedEndpointUrl(cleanUrl);
  }

  /// Devuelve `true` cuando existe una URL base válida para el módulo WebAR.
  static bool get isWebArConfigured => isUsableWebArUrl(webArBaseUrl);

  /// Valida la URL base del módulo WebAR con la misma política segura:
  /// `https://` en cualquier host o `http://` únicamente en loopback, sin
  /// placeholders, credenciales embebidas, parámetros de consulta ni fragmentos.
  static bool isUsableWebArUrl(String url) {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty || cleanUrl == _placeholderWebArUrl) return false;
    if (cleanUrl.contains('TU_WEBAR') || cleanUrl.contains('TU_PROYECTO')) {
      return false;
    }
    if (!isAllowedEndpointUrl(cleanUrl)) return false;
    final uri = Uri.tryParse(cleanUrl);
    if (uri == null || uri.hasQuery || uri.hasFragment) return false;
    return true;
  }
}
