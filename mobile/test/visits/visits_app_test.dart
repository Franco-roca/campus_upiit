// VisitsController dentro de la app completa (modo demostración): una sola
// instancia, ciclo de sesión de AppShell y callback del escáner. En el entorno
// de pruebas no hay cámara: el callback se invoca directamente como lo haría
// QrScannerPage. Ninguna prueba es una lectura física.
import 'package:campus_upiit_mobile/core/navigation/app_shell.dart';
import 'package:campus_upiit_mobile/core/theme/theme_controller.dart';
import 'package:campus_upiit_mobile/features/auth/services/auth_controller.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/events/services/events_controller.dart';
import 'package:campus_upiit_mobile/features/map/data/map_demo_coordinates.dart';
import 'package:campus_upiit_mobile/features/map/pages/qr_scanner_page.dart';
import 'package:campus_upiit_mobile/features/qr/data/qr_scan_source.dart';
import 'package:campus_upiit_mobile/features/visits/data/demo_visit_repository.dart';
import 'package:campus_upiit_mobile/features/visits/data/supabase_visit_repository.dart';
import 'package:campus_upiit_mobile/features/visits/services/visits_controller.dart';
import 'package:campus_upiit_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../map/map_test_helpers.dart';

/// Cuenta las limpiezas para detectar registros duplicados de la limpieza.
class _RepoEspia extends DemoVisitRepository {
  _RepoEspia({required super.currentUserId, required super.findPlace});
  int limpiezas = 0;

  @override
  Future<void> clearLocalData() {
    limpiezas++;
    return super.clearLocalData();
  }
}

class _App {
  late AuthController auth;
  late PlacesController places;
  late _RepoEspia repo;
  late VisitsController visits;
}

Future<_App> _abrirApp(WidgetTester tester, {bool conVisitas = true}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final preferences = AppPreferencesController();
  await preferences.load();
  final app = _App()
    ..auth = AuthController()
    ..places = PlacesController(localSeed: buildDemoPlacesWithMapCoordinates);
  await app.auth.initialize();
  app.repo = _RepoEspia(
    currentUserId: () => app.auth.profile?.id,
    findPlace: app.places.findById,
  );
  app.visits = VisitsController(repository: app.repo, pageSize: 50);
  await tester.pumpWidget(
    CampusUpiitApp(
      preferencesController: preferences,
      authController: app.auth,
      eventsController: EventsController(preferences: preferences),
      placesController: app.places,
      visitsController: conVisitas ? app.visits : null,
    ),
  );
  await tester.pumpAndSettle();
  await _iniciarSesion(tester);
  return app;
}

Future<void> _iniciarSesion(WidgetTester tester) async {
  final campos = find.byType(TextFormField);
  await tester.enterText(campos.at(0), 'visitante@campus.test');
  await tester.enterText(campos.at(1), 'password123');
  await tester.tap(find.text('Continuar'));
  await tester.pumpAndSettle();
  expect(find.text('Explorar'), findsOneWidget);
}

Future<void> _cerrarSesion(WidgetTester tester) async {
  // El aviso de visita (4 s) taparía la barra inferior.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Tú'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(find.text('Cerrar sesión'), 120);
  await tester.tap(find.text('Cerrar sesión'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Salir'));
  await tester.pumpAndSettle();
}

/// Con la cámara real iniciándose (indicador animado) pumpAndSettle no termina.
Future<void> _avanzar(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<QrScannerPage> _abrirEscaner(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Escanear código QR'));
  await _avanzar(tester);
  return tester.widget<QrScannerPage>(find.byType(QrScannerPage));
}

void main() {
  testWidgets(
    '11. una sola instancia de VisitsController en todas las sesiones, sin limpiezas duplicadas',
    (tester) async {
      await setPhoneSize(tester);
      final app = await _abrirApp(tester);
      final idUsuario = app.auth.profile!.id;
      expect(identical(tester.widget<AppShell>(find.byType(AppShell)).visitsController, app.visits), isTrue);
      expect(app.visits.userId, idUsuario);

      // Callback del escáner: cámara registra y avisa; manual no.
      final escaner = await _abrirEscaner(tester);
      final lugar = app.places.findByQrCode('estacionamiento')!;
      await escaner.onPlaceIdentified!(lugar, QrScanSource.manual);
      await _avanzar(tester);
      expect((await app.repo.fetchHistory()).visits, isEmpty);
      await escaner.onPlaceIdentified!(lugar, QrScanSource.camera);
      await _avanzar(tester);
      expect((await app.repo.fetchHistory()).visits, hasLength(1));
      expect(find.text('Visita registrada: Estacionamiento'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await _cerrarSesion(tester);
      expect(app.visits.userId, isNull);
      expect(app.visits.lastRegistration, isNull);
      expect(app.repo.limpiezas, 1);

      await _iniciarSesion(tester);
      expect(identical(tester.widget<AppShell>(find.byType(AppShell)).visitsController, app.visits), isTrue);
      expect(app.visits.userId, idUsuario);
      expect((await app.repo.fetchHistory()).visits, isEmpty, reason: 'la demo se borró al salir');

      await _cerrarSesion(tester);
      expect(app.repo.limpiezas, 2, reason: 'una limpieza por cierre, sin duplicados');
      expect(tester.takeException(), isNull);
    },
  );

  test('12. composición: demostración sin cliente, Supabase con cliente (50 por página)', () {
    final auth = AuthController();
    final places = PlacesController();
    final demo = buildVisitsController(client: null, auth: auth, places: places);
    expect(demo.repository, isA<DemoVisitRepository>());
    expect(demo.pageSize, 50);
    final client = SupabaseClient(
      'http://127.0.0.1:9',
      'clave-local-ficticia',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(client.dispose);
    final conectado = buildVisitsController(client: client, auth: auth, places: places);
    expect(conectado.repository, isA<SupabaseVisitRepository>());
    expect(conectado.repository, isNot(isA<DemoVisitRepository>()));
    expect(conectado.pageSize, 50);
  });

  testWidgets('12. sin controlador de visitas (modo conectado) el escáner no registra', (tester) async {
    await setPhoneSize(tester);
    await _abrirApp(tester, conVisitas: false);
    final escaner = await _abrirEscaner(tester);
    expect(escaner.onPlaceIdentified, isNull);
    await tester.pageBack();
    await tester.pumpAndSettle();
  });
}
