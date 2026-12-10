// Escáner QR con cámara SIMULADA (FakeCameraBackend): las lecturas se
// inyectan con emit() y no equivalen a leer un QR físico.
import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/place_detail_page.dart';
import 'package:campus_upiit_mobile/features/map/data/place_map_extension.dart';
import 'package:campus_upiit_mobile/features/map/pages/campus_map_focus_page.dart';
import 'package:campus_upiit_mobile/features/map/pages/qr_scanner_page.dart';
import 'package:campus_upiit_mobile/features/map/widgets/map_marker.dart';
import 'package:campus_upiit_mobile/features/qr/camera/qr_camera_backend.dart';
import 'package:campus_upiit_mobile/features/qr/data/qr_code_resolver.dart';
import 'package:campus_upiit_mobile/features/qr/data/qr_scan_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../map/map_test_helpers.dart';
import 'qr_test_helpers.dart';

final Finder _detalle = find.byType(PlaceDetailPage);
final Finder _feedback = find.byKey(const ValueKey<String>('qr-feedback'));

Future<void> _leer(
  WidgetTester tester,
  FakeCameraBackend cam,
  String raw,
) async {
  cam.emit(raw);
  await tester.pumpAndSettle();
}

Future<void> _escribir(WidgetTester tester, String texto) async {
  await tester.tap(find.byKey(const ValueKey<String>('qr-manual-button')));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const ValueKey<String>('qr-manual-field')),
    texto,
  );
  await tester.tap(find.byKey(const ValueKey<String>('qr-manual-submit')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'vista inicial: cámara iniciada tras el primer cuadro, marco e instrucciones',
    (tester) async {
      await setPhoneSize(tester);
      final cam = await pumpScanner(tester, await loadedDemoController(tester));
      expect(cam.starts, 1);
      expect(cam.running, isTrue);
      expect(
        find.byKey(const ValueKey<String>('fake-camera-preview')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('qr-scan-frame')),
        findsOneWidget,
      );
      expect(find.text('Escanear código QR'), findsOneWidget);
      expect(
        find.text('Coloca el código QR de la instalación dentro del recuadro'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('qr-manual-button')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('qr-catalog-loading')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'un QR válido abre una sola ficha aunque se lea en muchos cuadros',
    (tester) async {
      await setPhoneSize(tester);
      final places = await loadedDemoController(tester);
      final log = IdentifiedLog();
      final cam = await pumpScanner(
        tester,
        places,
        onPlaceIdentified: log.call,
      );
      for (var i = 0; i < 6; i++) {
        cam.emit('lab-fisica');
      }
      cam.emit('lobby'); // otro código mientras se resuelve: ignorado
      await tester.pumpAndSettle();
      expect(_detalle, findsOneWidget);
      expect(find.text('Laboratorio de física'), findsWidgets);
      expect(log.entries, <(String, QrScanSource)>[
        ('lab-fisica', QrScanSource.camera),
      ]);
      // Con la ficha abierta la cámara está detenida y se ignoran lecturas.
      expect(cam.running, isFalse);
      expect(cam.stops, greaterThanOrEqualTo(1));
      await _leer(tester, cam, 'lobby');
      expect(_detalle, findsOneWidget);
      expect(log.entries.length, 1);
    },
  );

  testWidgets(
    'al volver de la ficha se reanuda la cámara y se puede escanear otra vez',
    (tester) async {
      await setPhoneSize(tester);
      final places = await loadedDemoController(tester);
      final log = IdentifiedLog();
      final cam = await pumpScanner(
        tester,
        places,
        onPlaceIdentified: log.call,
      );
      await _leer(tester, cam, 'lab-fisica');
      final iniciosAntes = cam.starts;
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(_detalle, findsNothing);
      expect(find.byType(QrScannerPage), findsOneWidget);
      expect(cam.starts, iniciosAntes + 1);
      expect(cam.running, isTrue);
      // El mismo código, aún delante de la cámara, no reabre la ficha de inmediato.
      await _leer(tester, cam, 'lab-fisica');
      expect(_detalle, findsNothing);
      // Otro código sí.
      await _leer(tester, cam, 'lab-quimica');
      expect(_detalle, findsOneWidget);
      expect(find.text('Laboratorio de química'), findsWidgets);
      expect(log.entries.map((e) => e.$1), <String>[
        'lab-fisica',
        'lab-quimica',
      ]);
    },
  );

  testWidgets(
    'rechaza URLs, contenido malformado, inexistentes e inactivos sin abrir nada',
    (tester) async {
      await setPhoneSize(tester);
      final places = FakePlacesController(
        places: <Place>[
          testPlace('lab-fisica'),
          testPlace('cerrado', active: false),
        ],
      );
      final log = IdentifiedLog();
      final cam = await pumpScanner(
        tester,
        places,
        onPlaceIdentified: log.call,
      );
      final casos = <String, QrRejectReason>{
        'https://ejemplo.com/lab-fisica': QrRejectReason.externalLink,
        'LAB FISICA': QrRejectReason.malformed,
        'aula-999': QrRejectReason.notFound,
        'cerrado': QrRejectReason.inactive,
        'x' * 80: QrRejectReason.tooLong,
        '   ': QrRejectReason.empty,
      };
      for (final MapEntry(key: raw, value: motivo) in casos.entries) {
        await _leer(tester, cam, raw);
        expect(_detalle, findsNothing, reason: raw);
        expect(find.text(motivo.message), findsOneWidget, reason: raw);
      }
      expect(log.entries, isEmpty);
      expect(
        cam.running,
        isTrue,
        reason: 'el escáner sigue activo tras un rechazo',
      );
      // Tras los rechazos, un código válido funciona y limpia el aviso.
      await _leer(tester, cam, 'lab-fisica');
      expect(_detalle, findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(_feedback, findsNothing);
    },
  );

  testWidgets(
    'entrada manual: misma validación y origen manual, nunca de cámara',
    (tester) async {
      await setPhoneSize(tester);
      final places = await loadedDemoController(tester);
      final log = IdentifiedLog();
      await pumpScanner(tester, places, onPlaceIdentified: log.call);
      await _escribir(tester, 'https://ejemplo.com');
      expect(find.text(QrRejectReason.externalLink.message), findsOneWidget);
      expect(_detalle, findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey<String>('qr-manual-field')),
        'aula-999',
      );
      await tester.tap(find.byKey(const ValueKey<String>('qr-manual-submit')));
      await tester.pumpAndSettle();
      expect(find.text(QrRejectReason.notFound.message), findsOneWidget);
      // Mayúsculas al escribir: se convierten mientras se escribe.
      await tester.enterText(
        find.byKey(const ValueKey<String>('qr-manual-field')),
        'LAB-QUIMICA',
      );
      await tester.tap(find.byKey(const ValueKey<String>('qr-manual-submit')));
      await tester.pumpAndSettle();
      expect(_detalle, findsOneWidget);
      expect(find.text('Laboratorio de química'), findsWidgets);
      expect(log.entries, <(String, QrScanSource)>[
        ('lab-quimica', QrScanSource.manual),
      ]);
      // Se puede repetir el mismo identificador a mano tras cerrar la ficha.
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _escribir(tester, 'lab-quimica');
      expect(_detalle, findsOneWidget);
      expect(log.entries.length, 2);
    },
  );

  testWidgets(
    'la entrada manual no olvida el código que la cámara sigue viendo',
    (tester) async {
      await setPhoneSize(tester);
      final log = IdentifiedLog();
      final cam = await pumpScanner(
        tester,
        await loadedDemoController(tester),
        onPlaceIdentified: log.call,
      );
      await _leer(tester, cam, 'lab-fisica');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await _escribir(tester, 'lab-computo-2');
      expect(find.text('Laboratorio de cómputo 2'), findsWidgets);
      await tester.pageBack();
      await tester.pumpAndSettle();
      // Física sigue delante de la cámara: no debe reabrirse.
      await _leer(tester, cam, 'lab-fisica');
      expect(_detalle, findsNothing);
      expect(log.entries, <(String, QrScanSource)>[
        ('lab-fisica', QrScanSource.camera),
        ('lab-computo-2', QrScanSource.manual),
      ]);
    },
  );

  testWidgets(
    'las lecturas de cámara se ignoran con la entrada manual abierta',
    (tester) async {
      await setPhoneSize(tester);
      final cam = await pumpScanner(tester, await loadedDemoController(tester));
      await tester.tap(find.byKey(const ValueKey<String>('qr-manual-button')));
      await tester.pumpAndSettle();
      await _leer(tester, cam, 'lobby');
      expect(_detalle, findsNothing);
      expect(
        find.byKey(const ValueKey<String>('qr-manual-field')),
        findsOneWidget,
      );
    },
  );

  testWidgets('permiso de cámara denegado: aviso, reintento y entrada manual', (
    tester,
  ) async {
    await setPhoneSize(tester);
    final cam = FakeCameraBackend(
      problemOnStart: QrCameraProblem.permissionDenied,
    );
    await pumpScanner(tester, await loadedDemoController(tester), camera: cam);
    expect(
      find.byKey(const ValueKey<String>('qr-camera-problem')),
      findsOneWidget,
    );
    expect(find.text('Sin permiso de cámara'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('fake-camera-preview')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey<String>('qr-torch')), findsNothing);
    cam.problemOnStart = null; // el visitante concede el permiso
    await tester.tap(find.byKey(const ValueKey<String>('qr-camera-retry')));
    await tester.pumpAndSettle();
    expect(cam.starts, 2);
    expect(
      find.byKey(const ValueKey<String>('qr-camera-problem')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('fake-camera-preview')),
      findsOneWidget,
    );
  });

  testWidgets('sin cámara o sin soporte: solo entrada manual, que funciona', (
    tester,
  ) async {
    await setPhoneSize(tester);
    for (final (problema, titulo) in <(QrCameraProblem, String)>[
      (QrCameraProblem.noCamera, 'No se encontró una cámara'),
      (QrCameraProblem.unsupported, 'Escaneo no disponible'),
    ]) {
      final cam = FakeCameraBackend(problemOnStart: problema);
      await pumpScanner(
        tester,
        await loadedDemoController(tester),
        camera: cam,
      );
      expect(find.text(titulo), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('qr-camera-retry')),
        findsNothing,
      );
      await _escribir(tester, 'lobby');
      expect(_detalle, findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('error de inicio recuperable con Reintentar', (tester) async {
    await setPhoneSize(tester);
    final cam = FakeCameraBackend(problemOnStart: QrCameraProblem.failed);
    await pumpScanner(tester, await loadedDemoController(tester), camera: cam);
    expect(find.text('No se pudo iniciar la cámara'), findsOneWidget);
    cam.problemOnStart = null;
    await tester.tap(find.byKey(const ValueKey<String>('qr-camera-retry')));
    await tester.pumpAndSettle();
    expect(cam.running, isTrue);
  });

  testWidgets('linterna y cambio de cámara solo si el dispositivo los admite', (
    tester,
  ) async {
    await setPhoneSize(tester);
    final cam = await pumpScanner(tester, await loadedDemoController(tester));
    await tester.tap(find.byKey(const ValueKey<String>('qr-torch')));
    await tester.pumpAndSettle();
    expect(cam.torchToggles, 1);
    expect(find.byTooltip('Apagar linterna'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('qr-switch-camera')));
    await tester.pumpAndSettle();
    expect(cam.switches, 1);

    final sencilla = FakeCameraBackend(
      torchAvailable: false,
      multipleCameras: false,
    );
    await pumpScanner(
      tester,
      await loadedDemoController(tester),
      camera: sencilla,
    );
    expect(find.byKey(const ValueKey<String>('qr-torch')), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('qr-switch-camera')),
      findsNothing,
    );
  });

  testWidgets(
    'catálogo cargando y con error: estados, aviso al escanear y reintento con el mismo controlador',
    (tester) async {
      await setPhoneSize(tester);
      final places = FakePlacesController(loaded: false, loading: true);
      final cam = await pumpScanner(tester, places, settle: false);
      expect(
        find.byKey(const ValueKey<String>('qr-catalog-loading')),
        findsOneWidget,
      );
      cam.emit('lobby');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_detalle, findsNothing);
      expect(find.textContaining('todavía se están cargando'), findsOneWidget);

      places.emit(
        loaded: true,
        loading: false,
        error: 'No se pudo cargar la lista de instalaciones.',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('qr-catalog-error')),
        findsOneWidget,
      );
      places.onRefresh = () =>
          places.emit(places: <Place>[testPlace('lobby')], clearError: true);
      await tester.tap(find.byKey(const ValueKey<String>('qr-catalog-retry')));
      await tester.pumpAndSettle();
      expect(places.refreshCalls, 1);
      expect(
        find.byKey(const ValueKey<String>('qr-catalog-error')),
        findsNothing,
      );
      await _leer(tester, cam, 'lobby');
      expect(_detalle, findsOneWidget);
    },
  );

  testWidgets('ficha compartida: mismo controlador y favoritos compartidos', (
    tester,
  ) async {
    await setPhoneSize(tester);
    final places = await loadedDemoController(tester);
    final cam = await pumpScanner(tester, places);
    expect(
      identical(
        tester
            .widget<QrScannerPage>(find.byType(QrScannerPage))
            .placesController,
        places,
      ),
      isTrue,
    );
    await _leer(tester, cam, 'lab-biologia');
    final ficha = tester.widget<PlaceDetailPage>(_detalle);
    expect(identical(ficha.controller, places), isTrue);
    await tester.tap(find.text('Guardar lugar'));
    await tester.pumpAndSettle();
    final biologia = places.findByQrCode('lab-biologia')!;
    expect(places.isFavorite(biologia.id), isTrue);
    expect(
      places.favoritePlaces.map((p) => p.qrCode),
      contains('lab-biologia'),
    );
  });

  testWidgets(
    'Ver en el mapa desde una ficha abierta por QR enfoca el lugar y Atrás vuelve',
    (tester) async {
      await setPhoneSize(tester);
      PlaceDetailPage.mapLauncher = CampusMapFocusPage.open;
      PlaceDetailPage.canShowOnMap = (place) => place.canShowOnMap;
      addTearDown(() {
        PlaceDetailPage.mapLauncher = null;
        PlaceDetailPage.canShowOnMap = null;
      });
      final places = await loadedDemoController(tester);
      final cam = await pumpScanner(tester, places);
      await _leer(tester, cam, 'lab-computo-2');
      final boton = find.byKey(const ValueKey<String>('place-detail-open-map'));
      await tester.ensureVisible(boton);
      await tester.tap(boton);
      await tester.pumpAndSettle();
      expect(find.byType(CampusMapFocusPage), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('map-plan-planta_alta')),
        findsOneWidget,
      );
      final pin = tester.widget<MapMarker>(
        find.descendant(
          of: find.byKey(const ValueKey<String>('map-marker-lab-computo-2')),
          matching: find.byType(MapMarker),
        ),
      );
      expect(pin.selected, isTrue);
      expect(
        cam.running,
        isFalse,
        reason: 'cámara detenida mientras no se ve el escáner',
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(_detalle, findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(cam.running, isTrue);
    },
  );

  testWidgets(
    'ciclo de vida: se detiene en segundo plano, se reanuda y se libera al salir',
    (tester) async {
      await setPhoneSize(tester);
      final places = await loadedDemoController(tester);
      final cam = FakeCameraBackend();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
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
      await tester.pumpAndSettle();
      expect(cam.running, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(cam.running, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(cam.running, isTrue);

      // Con una ficha abierta, volver a primer plano NO enciende la cámara.
      await _leer(tester, cam, 'lobby');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(cam.running, isFalse);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(cam.running, isTrue);

      // Al salir del escáner se libera la cámara; las lecturas tardías no fallan.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(QrScannerPage), findsNothing);
      expect(cam.disposed, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'pantallas pequeñas y horizontales, tema claro y oscuro, sin desbordes',
    (tester) async {
      for (final tam in <Size>[
        const Size(320, 568),
        const Size(844, 390),
        const Size(640, 360),
        const Size(390, 844),
      ]) {
        for (final tema in <ThemeData>[AppTheme.light, AppTheme.dark]) {
          await setPhoneSize(tester, size: tam);
          final cam = await pumpScanner(
            tester,
            await loadedDemoController(tester),
            theme: tema,
          );
          expect(tester.takeException(), isNull, reason: '$tam');
          expect(
            find
                .byKey(const ValueKey<String>('qr-manual-button'))
                .hitTestable(),
            findsOneWidget,
            reason: '$tam',
          );
          await _leer(tester, cam, 'aula-999');
          expect(tester.takeException(), isNull, reason: '$tam con aviso');
          final marco = tester.getRect(
            find.byKey(const ValueKey<String>('qr-scan-frame')),
          );
          expect(marco.width, greaterThan(150), reason: '$tam');
        }
      }
    },
  );
}
