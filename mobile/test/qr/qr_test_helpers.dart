import 'dart:async';

import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/map/pages/qr_scanner_page.dart';
import 'package:campus_upiit_mobile/features/qr/camera/qr_camera_backend.dart';
import 'package:campus_upiit_mobile/features/qr/data/qr_scan_source.dart';
import 'package:campus_upiit_mobile/features/qr/state/qr_scan_gate.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Cámara SIMULADA para pruebas de widget. [emit] inyecta un texto como si la
/// cámara lo hubiera detectado: no es una lectura física de un código QR.
class FakeCameraBackend implements QrCameraBackend {
  FakeCameraBackend({
    this.problemOnStart,
    this.torchAvailable = true,
    this.multipleCameras = true,
  });

  QrCameraProblem? problemOnStart;

  /// Si es true, start() queda pendiente hasta completeStart() (cámara que
  /// tarda o nunca termina de iniciar).
  bool holdStarts = false;
  Completer<void>? _pending;

  /// Hay un inicio en curso sin terminar.
  bool get startPending => _pending != null;

  /// Termina el inicio pendiente (respuesta tardía de la plataforma).
  void completeStart() => _pending?.complete();

  bool torchAvailable;
  bool multipleCameras;

  final ValueNotifier<QrCameraState> _state = ValueNotifier<QrCameraState>(
    const QrCameraState(starting: true),
  );
  final StreamController<String> _codes = StreamController<String>.broadcast();

  int starts = 0;
  int stops = 0;
  int torchToggles = 0;
  int switches = 0;
  bool disposed = false;
  bool _torchOn = false;

  bool get running => _state.value.running;

  @override
  ValueListenable<QrCameraState> get state => _state;

  @override
  Stream<String> get codes => _codes.stream;

  /// Lectura simulada (no física).
  void emit(String raw) => _codes.add(raw);

  @override
  Widget buildPreview(BuildContext context) => const ColoredBox(
    key: ValueKey<String>('fake-camera-preview'),
    color: Color(0xFF333333),
  );

  void _publish() {
    _state.value = QrCameraState(
      running: true,
      torchAvailable: torchAvailable,
      torchOn: _torchOn,
      canSwitchCamera: multipleCameras,
    );
  }

  @override
  Future<void> start() async {
    if (disposed) return;
    // Como el backend real: mientras arranca, otro start() no hace nada.
    if (_pending != null) return;
    starts++;
    final problem = problemOnStart;
    if (problem != null) {
      _state.value = QrCameraState(problem: problem);
      return;
    }
    if (holdStarts) {
      _state.value = const QrCameraState(starting: true);
      final pending = _pending = Completer<void>();
      await pending.future;
      _pending = null;
      if (disposed) return;
    }
    _publish();
  }

  @override
  Future<void> stop() async {
    if (disposed) return;
    stops++;
    // Como mobile_scanner: stop() no interrumpe un inicio en curso.
    if (_pending != null) return;
    if (_state.value.problem == null) {
      _state.value = const QrCameraState();
    }
  }

  @override
  Future<void> toggleTorch() async {
    torchToggles++;
    _torchOn = !_torchOn;
    _publish();
  }

  @override
  Future<void> switchCamera() async => switches++;

  @override
  Future<void> dispose() async {
    disposed = true;
    await _codes.close();
  }
}

/// Registro de identificaciones para comprobar el punto de integración.
class IdentifiedLog {
  final List<(String, QrScanSource)> entries = <(String, QrScanSource)>[];
  void call(dynamic place, QrScanSource source) =>
      entries.add((place.qrCode as String, source));
}

Future<FakeCameraBackend> pumpScanner(
  WidgetTester tester,
  PlacesController places, {
  FakeCameraBackend? camera,
  QrPlaceIdentifiedCallback? onPlaceIdentified,
  ThemeData? theme,
  bool settle = true,
  List<FakeCameraBackend>? cameras,
  FakeCameraBackend Function()? newCamera,
  Duration cameraStartTimeout = const Duration(seconds: 10),
  QrScanGate? scanGate,
}) async {
  final cam = camera ?? FakeCameraBackend();
  // Primera cámara = [cam]; tras un tiempo límite el escáner pide otra nueva.
  var primera = true;
  QrCameraBackend fabrica() {
    final c = primera ? cam : (newCamera ?? FakeCameraBackend.new)();
    primera = false;
    cameras?.add(c);
    return c;
  }

  // Desmonta un escáner anterior: cada escáner crea su cámara una sola vez.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: QrScannerPage(
        placesController: places,
        cameraBackendFactory: fabrica,
        onPlaceIdentified: onPlaceIdentified,
        cameraStartTimeout: cameraStartTimeout,
        scanGate: scanGate,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // Con indicadores de progreso visibles pumpAndSettle no termina nunca.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }
  return cam;
}
