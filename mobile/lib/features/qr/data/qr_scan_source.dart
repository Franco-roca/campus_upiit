import 'dart:async';

import '../../catalog/models/place.dart';

/// Cómo se identificó una instalación en el escáner.
enum QrScanSource {
  /// Lectura real de la cámara.
  camera,

  /// Identificador escrito a mano por el visitante.
  manual,
}

/// PUNTO DE INTEGRACIÓN FUTURA CON VISITAS (no implementado en esta etapa).
///
/// [QrScannerPage] lo invoca una vez por instalación identificada, justo antes
/// de abrir la ficha. Cuando exista la RPC segura `register_visit`
/// (docs/integracion.md §9.9, migración 007 propuesta) se conectará aquí:
///
/// - Solo `source == QrScanSource.camera` podrá registrar una visita con
///   método `qr`; la entrada manual nunca registra visitas.
/// - Identificar un lugar por QR no demuestra presencia física: el registro
///   es informativo y la deduplicación (30 s por usuario + lugar + método)
///   la hace el servidor.
/// - Sin `user_id` enviado por el cliente ni inserts directos.
///
/// Hoy nadie lo implementa: no se simulan registros de visitas.
typedef QrPlaceIdentifiedCallback = FutureOr<void> Function(
  Place place,
  QrScanSource source,
);
