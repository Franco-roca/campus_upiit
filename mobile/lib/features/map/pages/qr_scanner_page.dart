import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../catalog/models/place.dart';
import '../../catalog/pages/place_detail_page.dart';
import '../../catalog/services/places_controller.dart';
import '../../qr/camera/qr_camera_backend.dart';
import '../../qr/data/qr_code_resolver.dart';
import '../../qr/data/qr_scan_source.dart';
import '../../qr/state/qr_scan_gate.dart';
import '../../qr/widgets/qr_manual_entry_sheet.dart';
import '../../qr/widgets/qr_scan_frame.dart';

/// Crea la cámara del escáner (en pruebas, una fuente simulada).
typedef QrCameraBackendFactory = QrCameraBackend Function();

/// Escáner de códigos QR de las instalaciones (Sprint 3).
///
/// - Lee con la cámara (mobile_scanner) o por entrada manual; ambos caminos
///   usan [resolveQrContent] contra el [PlacesController] compartido.
/// - Un QR válido abre la ficha compartida [PlaceDetailPage] (favoritos y
///   "Ver en el mapa" incluidos). Solo una ficha a la vez ([QrScanGate]).
/// - La cámara solo está activa con el escáner visible: se detiene al abrir
///   la ficha, al pasar la app a segundo plano y al salir.
/// - No registra visitas: [onPlaceIdentified] es el punto de integración.
/// - Si la cámara no termina de iniciar en [cameraStartTimeout] (solo cuenta el
///   tiempo con la app en primer plano, no el del diálogo de permisos), se
///   muestra un error recuperable y se sustituye la cámara por una nueva.
class QrScannerPage extends StatefulWidget {
  const QrScannerPage({
    super.key,
    required this.placesController,
    this.onPlaceIdentified,
    this.cameraBackendFactory,
    this.cameraStartTimeout = const Duration(seconds: 10),
    @visibleForTesting this.scanGate,
  });

  /// La misma instancia de Explorar, Mapa y Perfil.
  final PlacesController placesController;

  /// Punto de integración futura con `register_visit` (ver [QrScanSource]).
  final QrPlaceIdentifiedCallback? onPlaceIdentified;

  /// Cámara a usar; por defecto [MobileScannerCameraBackend].
  final QrCameraBackendFactory? cameraBackendFactory;

  /// Tiempo máximo para que la cámara termine de iniciar.
  final Duration cameraStartTimeout;

  /// Solo pruebas: bloqueo con reloj controlado.
  final QrScanGate? scanGate;

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage>
    with WidgetsBindingObserver {
  late QrCameraBackend _camera = _createCamera();
  late final QrScanGate _gate = widget.scanGate ?? QrScanGate();
  StreamSubscription<String>? _codes;

  /// Intento de inicio vigente; cualquier respuesta de otro se ignora.
  int _attempt = 0;

  /// Hay un inicio en curso (evita inicios concurrentes).
  bool _starting = false;

  /// Tiempo límite del inicio en curso (solo corre en primer plano).
  Timer? _startTimer;

  /// El último inicio superó el tiempo límite.
  bool _timedOut = false;

  /// Hay una ficha abierta encima del escáner.
  bool _detailOpen = false;

  /// La hoja de entrada manual está abierta (se ignoran lecturas de cámara).
  bool _manualOpen = false;

  /// La app está en primer plano.
  bool _appResumed = true;

  /// Último aviso para el visitante (código rechazado, catálogo no listo…).
  String? _feedback;

  PlacesController get _places => widget.placesController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listenCodes();
    // La vista previa debe estar montada antes de iniciar la cámara.
    WidgetsBinding.instance.addPostFrameCallback((_) => _resumeCamera());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _attempt++; // invalida un inicio en curso: no reactivará la cámara
    _startTimer?.cancel();
    unawaited(_codes?.cancel());
    unawaited(_camera.dispose());
    super.dispose();
  }

  QrCameraBackend _createCamera() =>
      (widget.cameraBackendFactory ?? MobileScannerCameraBackend.new)();

  void _listenCodes() {
    _codes = _camera.codes.listen((raw) {
      // Mientras arranca no se procesan lecturas: el bloqueo aún no ha
      // reiniciado su espera para el código que pudiera seguir a la vista.
      if (_starting) return;
      _process(raw, QrScanSource.camera);
    });
  }

  /// La cámara se puede usar: escáner visible y en primer plano.
  bool get _wantCamera => mounted && !_detailOpen && _appResumed;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _appResumed = true;
        if (_starting) {
          // Sigue el mismo inicio (p. ej. tras el diálogo de permisos): el
          // tiempo límite vuelve a contar desde ahora.
          _armStartTimer(_attempt);
        } else if (_canAutoResume) {
          _resumeCamera();
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _appResumed = false;
        // El tiempo del diálogo de permisos no cuenta como fallo de la cámara.
        _startTimer?.cancel();
        unawaited(_camera.stop());
    }
  }

  /// Reanudar sin que el visitante lo pida. Con un error (permiso denegado,
  /// sin soporte, tiempo límite) no se reintenta solo: al cerrarse el diálogo
  /// de permisos la app vuelve a primer plano y volver a pedirlo lo mostraría
  /// en bucle; tampoco al cerrar una ficha abierta por entrada manual. Solo
  /// Reintentar lo vuelve a pedir.
  bool get _canAutoResume => !_timedOut && _camera.state.value.problem == null;

  /// Inicia la cámara solo si el escáner está visible y en primer plano, con
  /// un único intento a la vez y un tiempo límite.
  Future<void> _resumeCamera() async {
    if (!_wantCamera || _starting) return;
    final attempt = ++_attempt;
    final camera = _camera;
    _starting = true;
    _setTimedOut(false);
    _armStartTimer(attempt);
    try {
      await camera.start();
    } catch (_) {
      // El backend publica sus propios errores en su estado.
    }
    // Respuesta de un intento invalidado (tiempo límite, cierre): se ignora.
    if (attempt != _attempt) return;
    _starting = false;
    _startTimer?.cancel();
    if (!_wantCamera) {
      // Terminó de iniciar con la app en segundo plano o la ficha abierta.
      unawaited(camera.stop());
      return;
    }
    // Recién (re)iniciada: el mismo código, si sigue a la vista, no reabre.
    _gate.restartCooldown();
  }

  void _armStartTimer(int attempt) {
    _startTimer?.cancel();
    if (!_appResumed) return;
    _startTimer = Timer(
      widget.cameraStartTimeout,
      () => _onStartTimeout(attempt),
    );
  }

  /// El inicio no terminó a tiempo: se invalida, se libera esa cámara (un
  /// Future.timeout no cancelaría la operación original) y se prepara una
  /// nueva para el siguiente intento.
  void _onStartTimeout(int attempt) {
    if (!mounted || attempt != _attempt || !_starting) return;
    _attempt++;
    _starting = false;
    final vieja = _camera;
    unawaited(_codes?.cancel());
    _camera = _createCamera();
    _listenCodes();
    unawaited(vieja.dispose());
    _setTimedOut(true);
  }

  void _setTimedOut(bool value) {
    if (!mounted || _timedOut == value) return;
    setState(() => _timedOut = value);
  }

  void _retryCamera() {
    _setTimedOut(false);
    unawaited(_resumeCamera());
  }

  Future<void> _process(String raw, QrScanSource source) async {
    if (!mounted || _detailOpen) return;
    if (source == QrScanSource.camera && _manualOpen) return;
    if (!_gate.tryAcquire(raw.trim())) return;

    final result = resolveQrContent(raw, _places);
    switch (result) {
      case QrResolved(:final place):
        await _openPlace(place, source);
      case QrRejected(:final reason):
        _gate.release();
        _setFeedback(reason.message);
      case QrCatalogUnavailable(:final loading):
        // Sin espera: en cuanto cargue el catálogo, el mismo código se resuelve.
        _gate.reset();
        _setFeedback(
          loading
              ? 'Las instalaciones todavía se están cargando. Vuelve a apuntar al código en unos segundos.'
              : 'No se pudo cargar la lista de instalaciones. Reintenta la carga para identificar el código.',
        );
    }
  }

  Future<void> _openPlace(Place place, QrScanSource source) async {
    _detailOpen = true;
    _setFeedback(null);
    // Punto de integración futura con visitas; hoy sin implementación.
    try {
      await widget.onPlaceIdentified?.call(place, source);
    } catch (_) {
      // Un fallo del registro futuro nunca debe impedir ver la ficha.
    }
    if (!mounted) return;
    // La cámara no queda activa mientras el escáner no está visible.
    await _camera.stop();
    if (!mounted) return;
    await PlaceDetailPage.open(context, controller: _places, place: place);
    if (!mounted) return;
    _detailOpen = false;
    _gate.release();
    if (_canAutoResume) unawaited(_resumeCamera());
  }

  Future<void> _openManualEntry() async {
    if (_detailOpen || _manualOpen) return;
    _manualOpen = true;
    final place = await QrManualEntrySheet.show(
      context,
      placesController: _places,
    );
    _manualOpen = false;
    if (!mounted || place == null) return;
    // Entrada deliberada: sin espera de repetición y sin olvidar el código que
    // la cámara pueda seguir viendo.
    if (!_gate.tryAcquireManual()) return;
    await _openPlace(place, QrScanSource.manual);
  }

  void _setFeedback(String? message) {
    if (!mounted || message == _feedback) return;
    setState(() => _feedback = message);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Escanear código QR'),
        actions: <Widget>[
          ValueListenableBuilder<QrCameraState>(
            valueListenable: _camera.state,
            builder: (context, state, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (state.torchAvailable)
                  IconButton(
                    key: const ValueKey<String>('qr-torch'),
                    tooltip: state.torchOn
                        ? 'Apagar linterna'
                        : 'Encender linterna',
                    onPressed: _camera.toggleTorch,
                    icon: Icon(
                      state.torchOn
                          ? Icons.flash_on_rounded
                          : Icons.flash_off_rounded,
                    ),
                  ),
                if (state.canSwitchCamera)
                  IconButton(
                    key: const ValueKey<String>('qr-switch-camera'),
                    tooltip: 'Cambiar de cámara',
                    onPressed: _camera.switchCamera,
                    icon: const Icon(Icons.cameraswitch_rounded),
                  ),
              ],
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.border),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontal =
                constraints.maxWidth > constraints.maxHeight &&
                constraints.maxHeight < 560;
            final camara = _CameraArea(
              key: ObjectKey(_camera),
              camera: _camera,
              timedOut: _timedOut,
              onRetry: _retryCamera,
            );
            final panel = _ScannerPanel(
              places: _places,
              feedback: _feedback,
              onManualEntry: _openManualEntry,
              compact: horizontal,
            );
            if (horizontal) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(flex: 3, child: camara),
                  SizedBox(
                    width: (constraints.maxWidth * 0.4).clamp(240, 360),
                    child: panel,
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: camara),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: constraints.maxHeight * 0.45,
                  ),
                  child: panel,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Vista de la cámara con el marco y los estados de carga y error.
class _CameraArea extends StatelessWidget {
  const _CameraArea({
    super.key,
    required this.camera,
    required this.timedOut,
    required this.onRetry,
  });

  final QrCameraBackend camera;
  final bool timedOut;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return ColoredBox(
      key: const ValueKey<String>('qr-camera-area'),
      color: Colors.black,
      child: ValueListenableBuilder<QrCameraState>(
        valueListenable: camera.state,
        builder: (context, state, _) {
          final problem = timedOut ? QrCameraProblem.timeout : state.problem;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (problem == null) camera.buildPreview(context),
              if (problem == null)
                QrScanFrame(color: palette.brandAccent, active: state.running),
              if (problem == null && !state.running)
                const Center(
                  key: ValueKey<String>('qr-camera-starting'),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      CircularProgressIndicator(color: Colors.white),
                      SizedBox(height: 12),
                      Text(
                        'Iniciando cámara…',
                        style: TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              if (problem != null)
                _CameraProblem(problem: problem, onRetry: onRetry),
            ],
          );
        },
      ),
    );
  }
}

class _CameraProblem extends StatelessWidget {
  const _CameraProblem({required this.problem, required this.onRetry});

  final QrCameraProblem problem;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final (
      IconData icon,
      String title,
      String body,
      bool retry,
    ) = switch (problem) {
      QrCameraProblem.permissionDenied => (
        Icons.no_photography_outlined,
        'Sin permiso de cámara',
        'Permite el acceso a la cámara en los ajustes del dispositivo o del navegador, o escribe el identificador de la instalación.',
        true,
      ),
      QrCameraProblem.unsupported => (
        Icons.videocam_off_outlined,
        'Escaneo no disponible',
        'Este dispositivo o navegador no admite el escaneo con cámara. Escribe el identificador de la instalación.',
        false,
      ),
      QrCameraProblem.noCamera => (
        Icons.videocam_off_outlined,
        'No se encontró una cámara',
        'Escribe el identificador impreso bajo el código QR.',
        false,
      ),
      QrCameraProblem.timeout => (
        Icons.timer_off_outlined,
        'La cámara no respondió',
        'La cámara tardó demasiado en iniciar. Reintenta o escribe el identificador de la instalación.',
        true,
      ),
      QrCameraProblem.failed => (
        Icons.error_outline_rounded,
        'No se pudo iniciar la cámara',
        'Reintenta o escribe el identificador de la instalación.',
        true,
      ),
    };
    return Center(
      key: const ValueKey<String>('qr-camera-problem'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 44, color: Colors.white70),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            if (retry) ...<Widget>[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                key: const ValueKey<String>('qr-camera-retry'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                ),
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Instrucciones, estado del catálogo, avisos y entrada manual.
class _ScannerPanel extends StatelessWidget {
  const _ScannerPanel({
    required this.places,
    required this.feedback,
    required this.onManualEntry,
    required this.compact,
  });

  final PlacesController places;
  final String? feedback;
  final VoidCallback onManualEntry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return ColoredBox(
      color: palette.background,
      child: ListenableBuilder(
        listenable: places,
        builder: (context, _) {
          final sinLugares = places.places.isEmpty;
          final cargando =
              sinLugares && (!places.hasLoaded || places.isLoading);
          final error = sinLugares && !cargando ? places.errorMessage : null;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              compact ? 12 : 16,
              20,
              compact ? 10 : 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          'Coloca el código QR de la instalación dentro del recuadro',
                          style: textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Lo encontrarás en la entrada del laboratorio o espacio. Al reconocerlo se abrirá su ficha.',
                          style: textTheme.bodySmall?.copyWith(
                            color: palette.textSecondary,
                          ),
                        ),
                        if (cargando) ...<Widget>[
                          const SizedBox(height: 12),
                          Row(
                            key: const ValueKey<String>('qr-catalog-loading'),
                            children: <Widget>[
                              const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Cargando instalaciones…',
                                  style: textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (error != null) ...<Widget>[
                          const SizedBox(height: 12),
                          _Notice(
                            key: const ValueKey<String>('qr-catalog-error'),
                            text: error,
                            action: TextButton(
                              key: const ValueKey<String>('qr-catalog-retry'),
                              onPressed: places.refresh,
                              child: const Text('Reintentar'),
                            ),
                          ),
                        ],
                        if (feedback != null) ...<Widget>[
                          const SizedBox(height: 12),
                          _Notice(
                            key: const ValueKey<String>('qr-feedback'),
                            text: feedback!,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // Siempre visible, aunque haya avisos en pantallas pequeñas.
                SizedBox(height: compact ? 10 : 14),
                OutlinedButton.icon(
                  key: const ValueKey<String>('qr-manual-button'),
                  onPressed: onManualEntry,
                  icon: const Icon(Icons.keyboard_outlined),
                  label: const Text('Escribir identificador'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: palette.dangerSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.info_outline_rounded, size: 18, color: palette.dangerText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: palette.dangerText),
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}
