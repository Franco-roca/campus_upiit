import 'dart:async';

import 'package:flutter/material.dart';

import '../../qr/data/qr_scan_source.dart';
import '../models/visit.dart';
import '../models/visit_registration.dart';
import 'visits_controller.dart';

/// `QrScannerPage.onPlaceIdentified` que registra visitas `qr`.
///
/// - Solo las lecturas de cámara registran; la entrada manual nunca.
/// - Vuelve de inmediato: el escáner espera este callback antes de abrir la
///   ficha, así que el registro corre en segundo plano y nunca la retrasa.
/// - El resultado se informa con un `SnackBar` solo si sigue la misma sesión y
///   [context] sigue montado. Un duplicado no muestra nada.
QrPlaceIdentifiedCallback qrVisitCallback(
  VisitsController visits,
  BuildContext context,
) {
  return (place, source) {
    if (source != QrScanSource.camera) return;
    unawaited(_registerAndReport(visits, context, place.id));
  };
}

Future<void> _registerAndReport(
  VisitsController visits,
  BuildContext context,
  String placeId,
) async {
  final user = visits.userId;
  final result = await visits.register(placeId, VisitMethod.qr);
  // null = la sesión terminó o cambió mientras se registraba.
  if (result == null || visits.userId != user || !context.mounted) return;
  final message = switch (result) {
    VisitRegistered(:final visit) => 'Visita registrada: ${visit.placeName}',
    VisitDuplicate() => null,
    // Sin red no se sabe si el servidor lo guardó: no se afirma lo contrario.
    VisitRegistrationFailed(:final failure)
        when failure.reason == VisitFailureReason.network =>
      'No se pudo confirmar el registro de la visita. ${failure.userMessage}',
    VisitRegistrationFailed(:final failure) =>
      'No se pudo registrar la visita. ${failure.userMessage}',
  };
  if (message == null) return;
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(content: Text(message)),
  );
}
