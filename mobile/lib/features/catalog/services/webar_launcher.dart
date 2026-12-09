import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/env_config.dart';
import '../models/place.dart';

/// Función encargada de abrir una URL externa hacia el módulo WebAR.
typedef WebArUrlOpener = Future<bool> Function(Uri uri);

/// Resultado de intentar abrir una instalación en el módulo WebAR (Sprint 4).
enum WebArLaunchStatus {
  launched,
  noModel,
  invalidQrCode,
  notConfigured,
  invalidBaseUrl,
  launchFailed,
}

@immutable
class WebArLaunchResult {
  const WebArLaunchResult({
    required this.status,
    this.uri,
    this.message,
  });

  final WebArLaunchStatus status;
  final Uri? uri;
  final String? message;

  bool get isSuccess => status == WebArLaunchStatus.launched;
}

/// Construye y abre enlaces hacia el módulo WebAR del Sprint 4 (`ar/`).
///
/// Contrato acordado con Sprint 4:
/// - Punto de entrada: `<WEBAR_BASE_URL>/?qr=<place.qrCode>`.
/// - Identificador: `Place.qrCode` (máximo 128 caracteres, validado también en
///   `ar/src/places.js`).
/// - Autenticación: sesiones independientes entre Flutter y WebAR. Nunca se
///   transmiten contraseñas, access tokens ni refresh tokens por URL. En el
///   navegador, WebAR conserva `?qr=...` tras iniciar sesión y persiste su
///   sesión en su propio origen mediante `@supabase/supabase-js`.
/// - Registro de visitas: abrir la ficha o el módulo WebAR no registra visitas
///   automáticamente (responsabilidad exclusiva del flujo QR de Sprint 3).
class WebArLauncher {
  WebArLauncher._();

  /// Longitud máxima aceptada por `ar/src/places.js` para el parámetro `qr`.
  static const int maxQrCodeLength = 128;

  /// Sobrescritura opcional únicamente para pruebas de widgets.
  @visibleForTesting
  static WebArUrlOpener? testUrlOpener;

  /// Sobrescritura opcional de `WEBAR_BASE_URL` únicamente para pruebas.
  @visibleForTesting
  static String? testBaseUrlOverride;

  /// Valida la instalación y la URL base configurada, y construye el enlace
  /// seguro hacia WebAR sin exponer credenciales ni parámetros de sesión.
  static WebArLaunchResult resolvePlaceUri(
    Place place, {
    String? baseUrlOverride,
  }) {
    if (!place.hasModel) {
      return const WebArLaunchResult(
        status: WebArLaunchStatus.noModel,
        message: 'Esta instalación aún no cuenta con un modelo 3D disponible.',
      );
    }

    final qrCode = place.qrCode.trim();
    if (qrCode.isEmpty || qrCode.length > maxQrCodeLength) {
      return const WebArLaunchResult(
        status: WebArLaunchStatus.invalidQrCode,
        message:
            'Esta instalación no tiene un identificador QR válido para abrir el visor 3D.',
      );
    }

    final rawBaseUrl =
        (baseUrlOverride ?? testBaseUrlOverride ?? EnvConfig.webArBaseUrl)
            .trim();
    if (rawBaseUrl.isEmpty ||
        rawBaseUrl.contains('TU_WEBAR') ||
        rawBaseUrl.contains('TU_PROYECTO')) {
      return const WebArLaunchResult(
        status: WebArLaunchStatus.notConfigured,
        message: 'El módulo WebAR no está configurado en este entorno.',
      );
    }

    if (!EnvConfig.isUsableWebArUrl(rawBaseUrl)) {
      return const WebArLaunchResult(
        status: WebArLaunchStatus.invalidBaseUrl,
        message:
            'La dirección configurada para el módulo WebAR no es válida o no es segura.',
      );
    }

    final baseUri = Uri.parse(rawBaseUrl);
    final normalizedPath = baseUri.path.isEmpty ? '/' : baseUri.path;
    final targetUri = baseUri.replace(
      path: normalizedPath,
      queryParameters: <String, String>{'qr': qrCode},
      fragment: null,
    );

    return WebArLaunchResult(
      status: WebArLaunchStatus.launched,
      uri: targetUri,
    );
  }

  /// Abre la instalación indicada en el módulo WebAR usando el navegador
  /// externo en Android/iOS (requerido por Scene Viewer / WebXR) o una nueva
  /// pestaña en Flutter Web para preservar la sesión actual de la aplicación.
  static Future<WebArLaunchResult> openPlace(
    Place place, {
    String? baseUrlOverride,
    WebArUrlOpener? urlOpener,
  }) async {
    final resolved = resolvePlaceUri(place, baseUrlOverride: baseUrlOverride);
    if (!resolved.isSuccess || resolved.uri == null) {
      return resolved;
    }

    final targetUri = resolved.uri!;
    final opener = urlOpener ?? testUrlOpener ?? _defaultUrlOpener;
    try {
      final launched = await opener(targetUri);
      if (!launched) {
        return WebArLaunchResult(
          status: WebArLaunchStatus.launchFailed,
          uri: targetUri,
          message:
              'No se pudo abrir el visor 3D/AR. Verifica que tengas un navegador disponible e inténtalo de nuevo.',
        );
      }
      return resolved;
    } catch (_) {
      return WebArLaunchResult(
        status: WebArLaunchStatus.launchFailed,
        uri: targetUri,
        message:
            'No se pudo abrir el visor 3D/AR. Verifica que tengas un navegador disponible e inténtalo de nuevo.',
      );
    }
  }

  static Future<bool> _defaultUrlOpener(Uri uri) {
    if (kIsWeb) {
      return launchUrl(uri, webOnlyWindowName: '_blank');
    }
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
