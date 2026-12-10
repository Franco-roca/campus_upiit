// Prueba de integración del escáner QR en dispositivo Android (modo
// demostración). Ejecutar con:
//   flutter drive --profile --no-dds --driver=test_driver/integration_test.dart \
//     --target=integration_test/qr_escaner_dispositivo_test.dart -d <dispositivo>
//
// IMPORTANTE: las lecturas de esta prueba vienen de una fuente SIMULADA
// (FakeCameraBackend): NO son lecturas ópticas de un código QR. La cámara
// física se valida a mano (ver mobile/lib/features/qr/README.md).
//
// Recorre la app completa con las mismas piezas que main.dart: inicio de sesión
// de demostración, escáner con el callback real de visitas (qrVisitCallback,
// como lo conecta AppShell), ficha, registro y deduplicación de visitas,
// entrada manual sin registro, historial, "Ver en el mapa" y cierre de sesión.
// Sin backend: no hay .env real ni SupabaseInitializer.
import 'package:campus_upiit_mobile/core/navigation/app_shell.dart';
import 'package:campus_upiit_mobile/core/theme/theme_controller.dart';
import 'package:campus_upiit_mobile/features/auth/services/auth_controller.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/place_detail_page.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/events/services/events_controller.dart';
import 'package:campus_upiit_mobile/features/map/data/map_demo_coordinates.dart';
import 'package:campus_upiit_mobile/features/map/data/place_map_extension.dart';
import 'package:campus_upiit_mobile/features/map/pages/campus_map_focus_page.dart';
import 'package:campus_upiit_mobile/features/map/pages/qr_scanner_page.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit.dart';
import 'package:campus_upiit_mobile/features/visits/pages/visit_history_page.dart';
import 'package:campus_upiit_mobile/features/visits/services/qr_visit_callback.dart';
import 'package:campus_upiit_mobile/features/visits/services/visits_controller.dart';
import 'package:campus_upiit_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/qr/qr_test_helpers.dart';

/// En el dispositivo los temporizadores corren en tiempo real.
Future<void> _esperar(WidgetTester t, Finder f, {int maxMs = 15000}) async {
  final reloj = Stopwatch()..start();
  while (reloj.elapsedMilliseconds < maxMs) {
    await t.pump(const Duration(milliseconds: 50));
    if (t.any(f)) return;
  }
  fail('No apareció ${f.describeMatch(Plurality.one)} en $maxMs ms');
}

/// Espera hasta que [f] cumpla [matcher] (p. ej. que desaparezca un aviso).
Future<void> _hasta(WidgetTester t, Finder f, Matcher matcher) async {
  final reloj = Stopwatch()..start();
  while (reloj.elapsedMilliseconds < 10000) {
    await t.pump(const Duration(milliseconds: 100));
    if (matcher.matches(f, <dynamic, dynamic>{})) {
      await _durante(t, 400);
      return;
    }
  }
  expect(f, matcher);
}

/// Avanza [ms] de tiempo real (la espera de repetición del escáner es real).
Future<void> _durante(WidgetTester t, int ms) async {
  final reloj = Stopwatch()..start();
  while (reloj.elapsedMilliseconds < ms) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _ocultarTeclado(WidgetTester t) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pump(const Duration(milliseconds: 300));
}

Future<void> _iniciarSesion(WidgetTester t) async {
  await _esperar(t, find.text('Iniciar sesión'));
  final campos = find.byType(TextFormField);
  await t.enterText(campos.at(0), 'visitante@campus.test');
  await t.enterText(campos.at(1), 'password123');
  await _ocultarTeclado(t);
  await t.tap(find.text('Continuar'));
  await _esperar(t, find.text('Explorar'));
  await _durante(t, 300);
}

/// Espera a que termine la transición de entrada (si no, hay dos botones de
/// volver en pantalla) y vuelve atrás.
Future<void> _volver(WidgetTester t) async {
  await _durante(t, 800);
  await t.pageBack();
  await _durante(t, 600);
}

Future<int> _visitas(VisitsController visits) async {
  await visits.loadHistory();
  return visits.history.length;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.reportData = <String, dynamic>{};
  final pasos = <String, Object>{};

  testWidgets(
    'escáner QR con fuente simulada, visitas e historial en el dispositivo',
    (t) async {
      t.testTextInput.register();
      addTearDown(t.testTextInput.unregister);
      // Preferencias en memoria: no toca las del dispositivo.
      SharedPreferences.setMockInitialValues(<String, Object>{});

      // Mismas piezas que main.dart en modo demostración.
      final preferences = AppPreferencesController();
      await preferences.load();
      final auth = AuthController();
      await auth.initialize();
      final places = PlacesController(
        localSeed: buildDemoPlacesWithMapCoordinates,
      );
      final visits = buildVisitsController(
        client: null,
        auth: auth,
        places: places,
      );
      PlaceDetailPage.mapLauncher = CampusMapFocusPage.open;
      PlaceDetailPage.canShowOnMap = (place) => place.canShowOnMap;
      await t.pumpWidget(
        CampusUpiitApp(
          preferencesController: preferences,
          authController: auth,
          eventsController: EventsController(preferences: preferences),
          placesController: places,
          visitsController: visits,
        ),
      );

      // 1. Inicio de sesión de demostración: AppShell abre la sesión de visitas.
      await _iniciarSesion(t);
      final usuario = auth.profile!.id;
      expect(visits.userId, usuario);
      expect(await _visitas(visits), 0);
      pasos['1_inicio_sesion_demo'] = 'ok';

      // 2. AppShell ofrece el escáner. No se abre el escáner real: usaría la
      //    cámara física y, en una instalación nueva, el diálogo de permisos
      //    pausaría la app (sin cuadros, la prueba no avanza). La conexión
      //    botón → QrScannerPage se cubre en test/visits/visits_app_test.dart
      //    y se validó a mano con la cámara física.
      expect(find.byTooltip('Escanear código QR'), findsOneWidget);
      pasos['2_boton_escaner_en_appshell'] = 'ok';

      // 3. Escáner con fuente SIMULADA y el callback real, conectado igual que
      //    AppShell._openQrScanner (mismo contexto y mismo controlador).
      final shell = t.element(find.byType(AppShell));
      final cam = FakeCameraBackend();
      Navigator.of(shell).push(
        MaterialPageRoute<void>(
          builder: (_) => QrScannerPage(
            placesController: places,
            onPlaceIdentified: qrVisitCallback(visits, shell),
            cameraBackendFactory: () => cam,
          ),
        ),
      );
      await _esperar(
        t,
        find.byKey(const ValueKey<String>('fake-camera-preview')),
      );
      await _durante(t, 500);
      expect(cam.running, isTrue);

      // 3a. QR válido: ficha + visita registrada (aviso visible).
      final fisica = places.findByQrCode('lab-fisica')!;
      cam.emit('lab-fisica');
      await _esperar(t, find.byType(PlaceDetailPage));
      expect(find.text(fisica.name), findsWidgets);
      await _esperar(t, find.text('Visita registrada: ${fisica.name}'));
      expect(await _visitas(visits), 1);
      expect(visits.history.single.method, VisitMethod.qr);
      pasos['3a_qr_valido_ficha_visita'] = 'ok';

      // 3b. Mismo QR otra vez dentro de 30 s: abre la ficha, sin otra visita.
      await _volver(t);
      await _durante(t, 3500); // espera de repetición del escáner (3 s)
      cam.emit('lab-fisica');
      await _esperar(t, find.byType(PlaceDetailPage));
      await _durante(t, 1500);
      expect(await _visitas(visits), 1, reason: 'deduplicación de 30 s');
      pasos['3b_dedupe_30s'] = 'ok';

      // 3c. Código desconocido: rechazado, sin ficha ni visita.
      await _volver(t);
      await _durante(t, 500);
      cam.emit('aula-999');
      await _durante(t, 1000);
      expect(find.byType(PlaceDetailPage), findsNothing);
      expect(await _visitas(visits), 1);
      pasos['3c_codigo_rechazado'] = 'ok';

      // 3d. Otro QR válido: segunda visita.
      final quimica = places.findByQrCode('lab-quimica')!;
      cam.emit('lab-quimica');
      await _esperar(t, find.byType(PlaceDetailPage));
      await _esperar(t, find.text('Visita registrada: ${quimica.name}'));
      expect(await _visitas(visits), 2);
      pasos['3d_segunda_visita'] = 'ok';

      // 4. Entrada manual: abre la ficha, nunca registra.
      await _volver(t);
      await _durante(t, 500);
      // El aviso de visita (4 s) tapa el botón de entrada manual.
      await _hasta(t, find.textContaining('Visita registrada'), findsNothing);
      await t.tap(find.byKey(const ValueKey<String>('qr-manual-button')));
      await _esperar(t, find.byKey(const ValueKey<String>('qr-manual-field')));
      await t.enterText(
        find.byKey(const ValueKey<String>('qr-manual-field')),
        'lab-computo-2',
      );
      // La hoja sigue entrando en pantalla: se envía con la acción del teclado
      // (onSubmitted), igual que el botón "Abrir ficha".
      await t.testTextInput.receiveAction(TextInputAction.go);
      await _esperar(t, find.byType(PlaceDetailPage));
      expect(
        find.text(places.findByQrCode('lab-computo-2')!.name),
        findsWidgets,
      );
      await _durante(t, 1500);
      expect(
        await _visitas(visits),
        2,
        reason: 'la entrada manual no registra',
      );
      pasos['4_manual_sin_registro'] = 'ok';

      // Cierra la ficha y el escáner: la cámara simulada se libera.
      await _volver(t);
      await _volver(t);
      expect(find.byType(QrScannerPage), findsNothing);
      expect(cam.disposed, isTrue);
      // El aviso de visita (4 s) taparía la barra inferior.
      await _durante(t, 4500);

      // 5. Historial: dos visitas, la más reciente primero; abre la ficha.
      await t.tap(find.text('Tú'));
      await _durante(t, 600);
      await t.scrollUntilVisible(find.text('Historial de visitas'), 120);
      await t.tap(find.text('Historial de visitas'));
      await _esperar(t, find.byType(VisitHistoryPage));
      await _esperar(t, find.text('2 visitas registradas'));
      final filas = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('visit-'),
      );
      expect(filas, findsNWidgets(2));
      await t.tap(filas.first);
      await _esperar(t, find.byType(PlaceDetailPage));
      expect(find.text(quimica.name), findsWidgets);
      pasos['5_historial'] = 'ok';

      // 6. "Ver en el mapa" desde la ficha.
      final verMapa = find.byKey(
        const ValueKey<String>('place-detail-open-map'),
      );
      await _durante(t, 800);
      await t.scrollUntilVisible(
        verMapa,
        120,
        scrollable: find
            .descendant(
              of: find.byType(PlaceDetailPage),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.tap(verMapa);
      await _esperar(t, find.byType(CampusMapFocusPage));
      await _durante(t, 1500);
      pasos['6_ver_en_mapa'] = 'ok';
      await _volver(t);
      await _volver(t);
      await _volver(t);

      // 7. Cierre de sesión: se borran las visitas de demostración.
      await t.scrollUntilVisible(find.text('Cerrar sesión'), 120);
      await t.tap(find.text('Cerrar sesión'));
      await _durante(t, 600);
      await t.tap(find.text('Salir'));
      await _iniciarSesion(t);
      expect(
        await _visitas(visits),
        0,
        reason: 'visitas demo borradas al salir',
      );
      pasos['7_cierre_sesion_limpia_visitas'] = 'ok';

      binding.reportData!['pasos'] = pasos;
    },
  );
}
