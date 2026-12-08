import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Problema que impide usar la cámara.
enum QrCameraProblem {
  /// El visitante negó el permiso de cámara.
  permissionDenied,

  /// El dispositivo o navegador no admite el escaneo.
  unsupported,

  /// No se encontró ninguna cámara.
  noCamera,

  /// Error al iniciar la cámara (se puede reintentar).
  failed,

  /// La cámara no terminó de iniciar en el tiempo límite (se puede reintentar).
  timeout,
}

/// Estado visible de la cámara para la interfaz del escáner.
@immutable
class QrCameraState {
  const QrCameraState({
    this.starting = false,
    this.running = false,
    this.problem,
    this.torchAvailable = false,
    this.torchOn = false,
    this.canSwitchCamera = false,
  });

  final bool starting;
  final bool running;
  final QrCameraProblem? problem;
  final bool torchAvailable;
  final bool torchOn;
  final bool canSwitchCamera;

  @override
  bool operator ==(Object other) =>
      other is QrCameraState &&
      other.starting == starting &&
      other.running == running &&
      other.problem == problem &&
      other.torchAvailable == torchAvailable &&
      other.torchOn == torchOn &&
      other.canSwitchCamera == canSwitchCamera;

  @override
  int get hashCode => Object.hash(
    starting,
    running,
    problem,
    torchAvailable,
    torchOn,
    canSwitchCamera,
  );
}

/// Cámara del escáner, separada de la pantalla para poder sustituirla por
/// una fuente simulada en las pruebas (las pruebas no son lecturas físicas).
abstract class QrCameraBackend {
  /// Estado de la cámara.
  ValueListenable<QrCameraState> get state;

  /// Contenido de texto de cada código detectado (dato no confiable).
  Stream<String> get codes;

  /// Vista previa de la cámara.
  Widget buildPreview(BuildContext context);

  /// Inicia o reanuda la cámara (pide el permiso la primera vez).
  Future<void> start();

  /// Detiene la cámara y libera el dispositivo.
  Future<void> stop();

  Future<void> toggleTorch();

  Future<void> switchCamera();

  /// Libera la cámara definitivamente.
  Future<void> dispose();
}

/// Cámara real con mobile_scanner. Cámara trasera, solo códigos QR.
///
/// En Android usa el modelo ML Kit incluido en la aplicación (configuración
/// por defecto del plugin): no descarga modelos en tiempo de ejecución.
class MobileScannerCameraBackend implements QrCameraBackend {
  MobileScannerCameraBackend()
    : _controller = MobileScannerController(
        autoStart: false,
        facing: CameraFacing.back,
        formats: const <BarcodeFormat>[BarcodeFormat.qrCode],
      ) {
    _controller.addListener(_sync);
  }

  final MobileScannerController _controller;
  final ValueNotifier<QrCameraState> _state = ValueNotifier<QrCameraState>(
    const QrCameraState(starting: true),
  );
  bool _disposed = false;

  @override
  ValueListenable<QrCameraState> get state => _state;

  @override
  Stream<String> get codes => _controller.barcodes
      .expand((capture) => capture.barcodes)
      .map((barcode) => barcode.rawValue)
      .where((value) => value != null)
      .cast<String>();

  void _sync() {
    if (_disposed) return;
    final value = _controller.value;
    QrCameraProblem? problem;
    final error = value.error;
    if (error != null) {
      problem = switch (error.errorCode) {
        MobileScannerErrorCode.permissionDenied =>
          QrCameraProblem.permissionDenied,
        MobileScannerErrorCode.unsupported => QrCameraProblem.unsupported,
        _ => QrCameraProblem.failed,
      };
    } else if (value.isInitialized && value.availableCameras == 0) {
      problem = QrCameraProblem.noCamera;
    }
    _state.value = QrCameraState(
      starting: value.isStarting,
      running: value.isRunning,
      problem: problem,
      torchAvailable:
          value.isRunning && value.torchState != TorchState.unavailable,
      torchOn: value.torchState == TorchState.on,
      canSwitchCamera: value.isRunning && (value.availableCameras ?? 0) > 1,
    );
  }

  @override
  Widget buildPreview(BuildContext context) => MobileScanner(
    controller: _controller,
    // La pantalla gestiona el ciclo de vida y muestra sus propios estados.
    useAppLifecycleState: false,
    errorBuilder: (context, error) => const SizedBox.shrink(),
    placeholderBuilder: (context) => const SizedBox.shrink(),
  );

  @override
  Future<void> start() async {
    if (_disposed) return;
    final value = _controller.value;
    if (value.isRunning || value.isStarting) return;
    try {
      await _controller.start();
    } on Object catch (_) {
      // Cualquier fallo de inicio (también de la plataforma) es recuperable:
      // se muestra el error con Reintentar y la entrada manual.
      _sync();
      if (_state.value.problem == null && !_disposed) {
        _state.value = const QrCameraState(problem: QrCameraProblem.failed);
      }
    }
  }

  @override
  Future<void> stop() async {
    if (_disposed) return;
    try {
      await _controller.stop();
    } on Object catch (_) {}
  }

  @override
  Future<void> toggleTorch() async {
    if (_disposed || !_state.value.torchAvailable) return;
    try {
      await _controller.toggleTorch();
    } on Object catch (_) {}
  }

  @override
  Future<void> switchCamera() async {
    if (_disposed || !_state.value.canSwitchCamera) return;
    try {
      await _controller.switchCamera();
    } on Object catch (_) {}
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _controller.removeListener(_sync);
    _state.dispose();
    try {
      await _controller.dispose();
    } on Object catch (_) {}
  }
}
