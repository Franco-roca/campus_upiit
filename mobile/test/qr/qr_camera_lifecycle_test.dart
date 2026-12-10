// Inicio y ciclo de vida de la cámara del escáner con cámara SIMULADA
// (FakeCameraBackend con inicios pendientes). Ninguna lectura es física.
import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/place_detail_page.dart';
import 'package:campus_upiit_mobile/features/map/pages/qr_scanner_page.dart';
import 'package:campus_upiit_mobile/features/qr/camera/qr_camera_backend.dart';
import 'package:campus_upiit_mobile/features/qr/data/qr_scan_source.dart';
import 'package:campus_upiit_mobile/features/qr/state/qr_scan_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../map/map_test_helpers.dart';
import 'qr_test_helpers.dart';

final Finder _iniciando = find.byKey(
  const ValueKey<String>('qr-camera-starting'),
);
final Finder _problema = find.byKey(
  const ValueKey<String>('qr-camera-problem'),
);
final Finder _reintentar = find.byKey(
  const ValueKey<String>('qr-camera-retry'),
);
final Finder _manual = find.byKey(const ValueKey<String>('qr-manual-button'));
final Finder _detalle = find.byType(PlaceDetailPage);

/// Con el indicador de "Iniciando cámara…" visible pumpAndSettle no termina.
Future<void> _avanzar(WidgetTester tester, Duration total) async {
  const paso = Duration(milliseconds: 250);
  for (var t = Duration.zero; t < total; t += paso) {
    await tester.pump(paso);
  }
}

void _ciclo(WidgetTester tester, List<AppLifecycleState> estados) {
  for (final e in estados) {
    tester.binding.handleAppLifecycleStateChanged(e);
  }
}

const _segundoPlano = <AppLifecycleState>[
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];
const _primerPlano = <AppLifecycleState>[
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
];

void main() {
  testWidgets(
    'inicio que no termina: a los 10 s error recuperable, entrada manual y cámara nueva al reintentar',
    (tester) async {
      await setPhoneSize(tester);
      final cam = FakeCameraBackend()..holdStarts = true;
      final camaras = <FakeCameraBackend>[];
      await pumpScanner(
        tester,
        await loadedDemoController(tester),
        camera: cam,
        cameras: camaras,
        settle: false,
      );
      expect(cam.starts, 1);
      await _avanzar(tester, const Duration(seconds: 9));
      expect(
        _iniciando,
        findsOneWidget,
        reason: 'aún dentro del tiempo límite',
      );
      expect(_problema, findsNothing);

      await _avanzar(tester, const Duration(seconds: 2));
      expect(_problema, findsOneWidget);
      expect(find.text('La cámara no respondió'), findsOneWidget);
      expect(_reintentar, findsOneWidget);
      expect(
        _manual.hitTestable(),
        findsOneWidget,
        reason: 'la entrada manual sigue disponible',
      );
      // La cámara colgada se libera y se prepara otra, sin iniciarla todavía.
      expect(cam.disposed, isTrue);
      expect(camaras, hasLength(2));
      expect(camaras[1].starts, 0);

      // Respuesta tardía del intento invalidado: no reactiva nada.
      cam.completeStart();
      await tester.pump();
      expect(cam.running, isFalse);
      expect(_problema, findsOneWidget);

      await tester.tap(_reintentar);
      await tester.pump();
      await tester.pump();
      expect(camaras[1].starts, 1);
      expect(camaras[1].running, isTrue);
      expect(_problema, findsNothing);
      expect(
        find.byKey(const ValueKey<String>('fake-camera-preview')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'reintentos consecutivos: un solo inicio a la vez y cada intento nuevo invalida al anterior',
    (tester) async {
      await setPhoneSize(tester);
      final cam = FakeCameraBackend()..holdStarts = true;
      final camaras = <FakeCameraBackend>[];
      await pumpScanner(
        tester,
        await loadedDemoController(tester),
        camera: cam,
        cameras: camaras,
        newCamera: () => FakeCameraBackend()..holdStarts = true,
        settle: false,
      );
      await _avanzar(tester, const Duration(seconds: 11));
      await tester.tap(_reintentar);
      await tester.pump();
      expect(
        _reintentar,
        findsNothing,
        reason: 'no se ofrece otro reintento mientras arranca',
      );
      // Más peticiones de inicio (p. ej. reanudaciones) mientras arranca: ignoradas.
      for (var i = 0; i < 3; i++) {
        _ciclo(tester, const <AppLifecycleState>[
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]);
        await tester.pump();
      }
      expect(camaras[1].starts, 1, reason: 'sin inicios concurrentes');
      // El segundo intento también se cuelga: nuevo error recuperable y otra cámara.
      await _avanzar(tester, const Duration(seconds: 11));
      expect(_problema, findsOneWidget);
      expect(camaras, hasLength(3));
      expect(camaras[1].disposed, isTrue);
      camaras[1].completeStart(); // respuesta tardía ignorada
      await tester.pump();
      expect(camaras[1].running, isFalse);
    },
  );

  testWidgets(
    'el tiempo del diálogo de permisos (app inactiva) no cuenta como fallo',
    (tester) async {
      await setPhoneSize(tester);
      final cam = FakeCameraBackend()..holdStarts = true;
      await pumpScanner(
        tester,
        await loadedDemoController(tester),
        camera: cam,
        settle: false,
      );
      _ciclo(tester, const <AppLifecycleState>[AppLifecycleState.inactive]);
      await _avanzar(tester, const Duration(seconds: 30));
      expect(
        _problema,
        findsNothing,
        reason: 'el visitante decide el permiso sin prisa',
      );
      _ciclo(tester, const <AppLifecycleState>[AppLifecycleState.resumed]);
      await _avanzar(tester, const Duration(seconds: 9));
      expect(_problema, findsNothing);
      expect(
        cam.starts,
        1,
        reason: 'continúa el mismo inicio, sin otro concurrente',
      );
      cam.completeStart();
      await tester.pump();
      expect(cam.running, isTrue);
      await _avanzar(tester, const Duration(seconds: 3));
      expect(
        _problema,
        findsNothing,
        reason: 'el temporizador se cancela al terminar',
      );
    },
  );

  testWidgets(
    'pausa durante el inicio: si responde en segundo plano se detiene y al volver se reanuda',
    (tester) async {
      await setPhoneSize(tester);
      final cam = FakeCameraBackend()..holdStarts = true;
      await pumpScanner(
        tester,
        await loadedDemoController(tester),
        camera: cam,
        settle: false,
      );
      _ciclo(tester, _segundoPlano);
      await tester.pump();
      cam.completeStart();
      await tester.pump();
      expect(cam.running, isFalse, reason: 'no queda activa en segundo plano');
      cam.holdStarts = false;
      _ciclo(tester, _primerPlano);
      await tester.pump();
      expect(cam.running, isTrue);
      expect(cam.starts, 2);
    },
  );

  testWidgets('inicio que falla: error recuperable y reintento', (
    tester,
  ) async {
    await setPhoneSize(tester);
    final cam = FakeCameraBackend()..holdStarts = true;
    await pumpScanner(
      tester,
      await loadedDemoController(tester),
      camera: cam,
      settle: false,
    );
    cam
      ..problemOnStart = null
      ..completeStart();
    await tester.pump();
    expect(cam.running, isTrue);
  });

  testWidgets(
    'cerrar el escáner durante el inicio: la respuesta tardía no reactiva la cámara',
    (tester) async {
      await setPhoneSize(tester);
      final places = await loadedDemoController(tester);
      final cam = FakeCameraBackend()..holdStarts = true;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => QrScannerPage(
                        placesController: places,
                        cameraBackendFactory: () => cam,
                      ),
                    ),
                  ),
                  child: const Text('Abrir escáner'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir escáner'));
      await _avanzar(tester, const Duration(seconds: 1));
      expect(cam.startPending, isTrue);
      await tester.pageBack();
      await _avanzar(tester, const Duration(seconds: 1));
      expect(find.byType(QrScannerPage), findsNothing);
      expect(cam.disposed, isTrue);
      cam.completeStart();
      await _avanzar(tester, const Duration(seconds: 12));
      expect(cam.running, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'el mismo QR no reabre la ficha aunque la cámara tarde más de 3 s en reanudarse',
    (tester) async {
      await setPhoneSize(tester);
      var ahora = DateTime(2026, 12, 8, 10);
      final gate = QrScanGate(clock: () => ahora);
      final log = IdentifiedLog();
      final cam = await pumpScanner(
        tester,
        await loadedDemoController(tester),
        onPlaceIdentified: log.call,
        scanGate: gate,
      );
      cam.emit('lab-fisica');
      await tester.pumpAndSettle();
      expect(_detalle, findsOneWidget);

      // Se cierra la ficha con el QR delante; la cámara tarda 5 s en reanudarse.
      cam.holdStarts = true;
      await tester.pageBack();
      await _avanzar(tester, const Duration(seconds: 1));
      ahora = ahora.add(const Duration(seconds: 5));
      cam.emit('lab-fisica'); // lectura durante el arranque: se ignora
      await tester.pump();
      cam.completeStart();
      await tester.pump();
      expect(cam.running, isTrue);
      for (var i = 0; i < 3; i++) {
        ahora = ahora.add(const Duration(seconds: 2));
        cam.emit('lab-fisica'); // sigue delante: no reabre
        await tester.pump();
      }
      expect(_detalle, findsNothing);

      // Un código distinto sí se procesa.
      cam.holdStarts = false;
      cam.emit('lab-quimica');
      await tester.pumpAndSettle();
      expect(find.text('Laboratorio de química'), findsWidgets);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Física retirada más de 3 s: una nueva lectura deliberada vuelve a abrirla.
      ahora = ahora.add(const Duration(seconds: 4));
      cam.emit('lab-fisica');
      await tester.pumpAndSettle();
      expect(find.text('Laboratorio de física'), findsWidgets);
      expect(log.entries, <(String, QrScanSource)>[
        ('lab-fisica', QrScanSource.camera),
        ('lab-quimica', QrScanSource.camera),
        ('lab-fisica', QrScanSource.camera),
      ], reason: 'un callback de visitas por lectura aceptada');
    },
  );

  testWidgets(
    'permiso denegado: volver a primer plano no vuelve a pedirlo (sin bucle); solo Reintentar lo pide',
    (tester) async {
      await setPhoneSize(tester);
      final cam = FakeCameraBackend(
        problemOnStart: QrCameraProblem.permissionDenied,
      );
      await pumpScanner(
        tester,
        await loadedDemoController(tester),
        camera: cam,
      );
      expect(find.text('Sin permiso de cámara'), findsOneWidget);
      // El diálogo del sistema se cierra: la app pasa por inactive → resumed.
      for (var i = 0; i < 3; i++) {
        _ciclo(tester, const <AppLifecycleState>[
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]);
        await tester.pump();
      }
      expect(cam.starts, 1, reason: 'no se vuelve a pedir el permiso solo');
      await tester.tap(_reintentar);
      await tester.pumpAndSettle();
      expect(cam.starts, 2);
    },
  );

  testWidgets(
    'tras el tiempo límite, volver a primer plano no reinicia la cámara sola',
    (tester) async {
      await setPhoneSize(tester);
      final cam = FakeCameraBackend()..holdStarts = true;
      final camaras = <FakeCameraBackend>[];
      await pumpScanner(
        tester,
        await loadedDemoController(tester),
        camera: cam,
        cameras: camaras,
        settle: false,
      );
      await _avanzar(tester, const Duration(seconds: 11));
      expect(_problema, findsOneWidget);
      _ciclo(tester, _segundoPlano);
      _ciclo(tester, _primerPlano);
      await tester.pump();
      expect(camaras[1].starts, 0);
      expect(_problema, findsOneWidget);
    },
  );

  for (final problema in <QrCameraProblem>[
    QrCameraProblem.permissionDenied,
    QrCameraProblem.failed,
  ]) {
    testWidgets(
      '${problema.name}: cerrar una ficha abierta por entrada manual no reinicia la cámara sola',
      (tester) async {
        await setPhoneSize(tester);
        final cam = FakeCameraBackend(problemOnStart: problema);
        await pumpScanner(
          tester,
          await loadedDemoController(tester),
          camera: cam,
        );
        expect(cam.starts, 1);
        await tester.tap(_manual);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const ValueKey<String>('qr-manual-field')),
          'lab-fisica',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('qr-manual-submit')),
        );
        await tester.pumpAndSettle();
        expect(_detalle, findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(
          cam.starts,
          1,
          reason: 'sin pedir de nuevo el permiso al cerrar la ficha',
        );
        expect(_problema, findsOneWidget);
        await tester.tap(_reintentar);
        await tester.pumpAndSettle();
        expect(cam.starts, 2, reason: 'solo Reintentar vuelve a iniciar');
      },
    );
  }

  test('restartCooldown cuenta la espera desde que la cámara vuelve, no desde el cierre de la ficha', () {
    var ahora = DateTime(2026, 12, 8, 10);
    final gate = QrScanGate(clock: () => ahora);
    expect(gate.tryAcquire('lab-fisica'), isTrue);
    gate.release();
    ahora = ahora.add(const Duration(seconds: 5)); // la cámara tarda en volver
    gate.restartCooldown();
    expect(gate.tryAcquire('lab-fisica'), isFalse);
    expect(gate.tryAcquire('lab-quimica'), isTrue);
    gate.release();
    // Ocupado (ficha abierta): restartCooldown no hace nada.
    expect(gate.tryAcquireManual(), isTrue);
    gate.restartCooldown();
    expect(gate.isBusy, isTrue);
  });
}
