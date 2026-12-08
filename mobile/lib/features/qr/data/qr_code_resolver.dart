import '../../catalog/models/place.dart';
import '../../catalog/services/places_controller.dart';

/// Validación y resolución del contenido de un código QR de instalación.
///
/// Es la ÚNICA puerta de entrada para el escáner y para la entrada manual:
/// ambos llaman a [resolveQrContent] con el texto leído o escrito.
///
/// Contenido aceptado en esta etapa: el identificador oficial `qr_code` de un
/// lugar (`^[a-z0-9-]{1,64}$`), el mismo que codifica el panel administrativo.
/// El contenido escaneado es un dato no confiable: nunca se abre como enlace,
/// nunca se ejecuta y nunca se consulta fuera del catálogo compartido.
/// Los enlaces de WebAR (`?qr=`) se integrarán más adelante.
const int qrCodeMaxLength = 64;

/// Formato oficial de `places.qr_code`.
final RegExp qrCodePattern = RegExp(r'^[a-z0-9-]{1,64}$');

/// Esquema de URI (`https:`, `intent:`, `tel:`, `javascript:`…) o dominio web.
final RegExp _linkPattern = RegExp(
  r'^(?:[a-z][a-z0-9+.\-]*:|www\.)|://',
  caseSensitive: false,
);

/// Motivo por el que se rechaza un contenido.
enum QrRejectReason {
  empty('El código está vacío.'),
  tooLong(
    'El código es demasiado largo para ser un identificador de instalación.',
  ),
  externalLink(
    'Este código contiene un enlace o una acción externa. Por seguridad no se abre.',
  ),
  malformed('Este código no es un identificador de instalación del campus.'),
  notFound('No hay ninguna instalación del campus con este identificador.'),
  inactive('Esta instalación no está disponible por ahora.');

  const QrRejectReason(this.message);

  /// Mensaje para el visitante, en español.
  final String message;
}

/// Resultado de validar el formato, sin consultar el catálogo.
sealed class QrValidation {
  const QrValidation();
}

/// El contenido tiene el formato oficial; [code] ya está normalizado.
final class QrValidCode extends QrValidation {
  const QrValidCode(this.code);
  final String code;
}

/// El contenido no tiene el formato oficial.
final class QrInvalidCode extends QrValidation {
  const QrInvalidCode(this.reason);
  final QrRejectReason reason;
}

/// Comprueba el formato. Solo se recortan los espacios y saltos de línea de
/// los extremos (algunos generadores los añaden); no se cambian mayúsculas ni
/// se extraen identificadores de dentro de otros textos.
QrValidation validateQrContent(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return const QrInvalidCode(QrRejectReason.empty);
  if (_linkPattern.hasMatch(text)) {
    return const QrInvalidCode(QrRejectReason.externalLink);
  }
  if (text.length > qrCodeMaxLength) {
    return const QrInvalidCode(QrRejectReason.tooLong);
  }
  if (!qrCodePattern.hasMatch(text)) {
    return const QrInvalidCode(QrRejectReason.malformed);
  }
  return QrValidCode(text);
}

/// Resultado de resolver un contenido contra el catálogo compartido.
sealed class QrResolution {
  const QrResolution();
}

/// Identificador oficial de una instalación activa del catálogo.
final class QrResolved extends QrResolution {
  const QrResolved(this.place);
  final Place place;
}

/// Contenido rechazado (formato, inexistente o inactivo).
final class QrRejected extends QrResolution {
  const QrRejected(this.reason, {this.code});
  final QrRejectReason reason;

  /// Identificador con formato válido, si lo tenía (inexistente o inactivo).
  final String? code;
}

/// El catálogo todavía no permite resolver: está cargando o falló sin datos.
final class QrCatalogUnavailable extends QrResolution {
  const QrCatalogUnavailable({required this.loading, this.error});
  final bool loading;
  final String? error;
}

/// Valida [raw] y busca la instalación en el [PlacesController] compartido
/// mediante `findByQrCode`. No consulta Supabase ni ninguna otra fuente.
QrResolution resolveQrContent(String raw, PlacesController places) {
  final validation = validateQrContent(raw);
  final String code;
  switch (validation) {
    case QrInvalidCode(:final reason):
      return QrRejected(reason);
    case QrValidCode(code: final valid):
      code = valid;
  }

  final hayLugares = places.places.isNotEmpty;
  if (!hayLugares) {
    if (!places.hasLoaded || places.isLoading) {
      return const QrCatalogUnavailable(loading: true);
    }
    if (places.errorMessage != null) {
      return QrCatalogUnavailable(loading: false, error: places.errorMessage);
    }
  }

  final place = places.findByQrCode(code);
  if (place == null) return QrRejected(QrRejectReason.notFound, code: code);
  if (!place.active) return QrRejected(QrRejectReason.inactive, code: code);
  return QrResolved(place);
}
