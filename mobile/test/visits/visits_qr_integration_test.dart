// Registro de visitas desde el escáner con cámara SIMULADA (FakeCameraBackend):
// las lecturas se inyectan con emit() y no equivalen a leer un QR físico.
import 'dart:async';

import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/features/catalog/data/local_seed_places.dart';
import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/place_detail_page.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/map/pages/qr_scanner_page.dart';
import 'package:campus_upiit_mobile/features/qr/data/qr_scan_source.dart';
import 'package:campus_upiit_mobile/features/visits/data/demo_visit_repository.dart';
import 'package:campus_upiit_mobile/features/visits/data/visit_repository.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit_registration.dart';
import 'package:campus_upiit_mobile/features/visits/services/qr_visit_callback.dart';
import 'package:campus_upiit_mobile/features/visits/services/visits_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../map/map_test_helpers.dart';
import '../qr/qr_test_helpers.dart';
import 'visits_test_helpers.dart';

final Finder _ficha = find.byType(PlaceDetailPage);
final Finder _aviso = find.byType(SnackBar);

/// Repositorio cuyo registro queda pendiente hasta que la prueba lo resuelve.
class _RepoPendiente implements VisitRepository {
  final registros = <Completer<VisitRegistration>>[];

  @override
  Future<VisitRegistration> registerVisit({
    required String placeId,
    required VisitMethod method,
  }) {
    final c = Completer<VisitRegistration>();
    registros.add(c);
    return c.future;
  }

  @override
  Future<VisitHistoryResult> fetchHistory({int limit = 20, Visit? after}) async =>
      const VisitHistoryResult(<Visit>[], hasMore: false);

  @override
  Future<void> clearLocalData() async {}
}

Visit _visita(String placeId) => Visit(
  id: 'demo-visit-000001',
  placeId: placeId,
  method: VisitMethod.qr,
  visitedAt: DateTime.utc(2026, 12, 7, 15),
  place: lugar(placeId),
  isDemo: true,
);

class _Entorno {
  _Entorno(this.places) {
    repo = DemoVisitRepository(
      currentUserId: () => usuario,
      findPlace: places.findById,
      clock: () => ahora,
    );
    visits = VisitsController(repository: repo)..startSession('usuario-a');
  }

  final PlacesController places;
  late final DemoVisitRepository repo;
  late final VisitsController visits;
  String? usuario = 'usuario-a';
  DateTime ahora = DateTime.utc(2026, 12, 7, 15);

  Future<List<Visit>> guardadas() async => (await repo.fetchHistory()).visits;
}

/// Escáner con el callback real de visitas y la cámara simulada.
Future<FakeCameraBackend> _abrirEscaner(
  WidgetTester tester,
  PlacesController places,
  VisitsController visits,
) async {
  await setPhoneSize(tester);
  final cam = FakeCameraBackend();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => QrScannerPage(
          placesController: places,
          cameraBackendFactory: () => cam,
          onPlaceIdentified: qrVisitCallback(visits, context),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return cam;
}

Future<void> _leer(WidgetTester tester, FakeCameraBackend cam, String raw) async {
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

/// Deja que el SnackBar visible termine (4 s) para no confundirlo con otro.
Future<void> _esperarAvisos(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('1. lectura válida con cámara: registra una visita qr y avisa', (tester) async {
    final e = _Entorno(await loadedDemoController(tester));
    final cam = await _abrirEscaner(tester, e.places, e.visits);
    await _leer(tester, cam, 'estacionamiento');

    expect(_ficha, findsOneWidget);
    final v = (await e.guardadas()).single;
    expect(v.method, VisitMethod.qr);
    expect(v.place?.qrCode, 'estacionamiento');
    expect(find.text('Visita registrada: Estacionamiento'), findsOneWidget);
  });

  testWidgets('2. la entrada manual abre la ficha pero no registra', (tester) async {
    final e = _Entorno(await loadedDemoController(tester));
    await _abrirEscaner(tester, e.places, e.visits);
    await _escribir(tester, 'estacionamiento');

    expect(_ficha, findsOneWidget);
    expect(await e.guardadas(), isEmpty);
    expect(_aviso, findsNothing);
  });

  testWidgets('3. lecturas inválidas o desconocidas no registran', (tester) async {
    final e = _Entorno(await loadedDemoController(tester));
    final cam = await _abrirEscaner(tester, e.places, e.visits);
    for (final raw in <String>['https://example.com/x', 'NO VALIDO!!', 'no-existe']) {
      await _leer(tester, cam, raw);
      expect(_ficha, findsNothing, reason: raw);
    }
    expect(await e.guardadas(), isEmpty);
    expect(_aviso, findsNothing);
  });

  testWidgets('4. instalación inactiva: ni el escáner ni el repositorio registran', (tester) async {
    final places = PlacesController(
      localSeed: () => <Place>[...buildLocalSeedPlaces(), lugar('cerrado', active: false)],
    );
    final carga = places.refresh();
    await tester.pump(const Duration(milliseconds: 200));
    await carga;
    final e = _Entorno(places);
    final cam = await _abrirEscaner(tester, places, e.visits);

    await _leer(tester, cam, 'cerrado');
    expect(_ficha, findsNothing);

    // Aunque llegara al callback, el repositorio la rechaza y se informa.
    final ctx = tester.element(find.byType(QrScannerPage));
    qrVisitCallback(e.visits, ctx)(lugar('cerrado', active: false), QrScanSource.camera);
    await tester.pumpAndSettle();
    expect(await e.guardadas(), isEmpty);
    expect(find.textContaining('No se pudo registrar la visita'), findsOneWidget);
  });

  testWidgets('5. dos lecturas equivalentes en 30 s: un solo registro y un solo aviso', (tester) async {
    final e = _Entorno(await loadedDemoController(tester));
    final cam = await _abrirEscaner(tester, e.places, e.visits);
    await _leer(tester, cam, 'estacionamiento');
    await _esperarAvisos(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    // Otro código entre medias: el escáner ignora el mismo código 3 s (reloj real).
    await _leer(tester, cam, 'entrada-principal');
    await _esperarAvisos(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();

    e.ahora = e.ahora.add(const Duration(seconds: 10));
    await _leer(tester, cam, 'estacionamiento');
    expect(_ficha, findsOneWidget);
    expect(e.visits.lastRegistration, isA<VisitDuplicate>());
    expect((await e.guardadas()).map((v) => v.place?.qrCode),
        <String>['entrada-principal', 'estacionamiento']);
    expect(_aviso, findsNothing, reason: 'un duplicado no avisa');
  });

  testWidgets('6. la ficha se abre aunque el repositorio no haya respondido', (tester) async {
    final repo = _RepoPendiente();
    final visits = VisitsController(repository: repo)..startSession('usuario-a');
    final cam = await _abrirEscaner(tester, await loadedDemoController(tester), visits);
    await _leer(tester, cam, 'estacionamiento');

    expect(_ficha, findsOneWidget);
    expect(visits.isRegistering, isTrue);
    repo.registros.single.complete(VisitRegistered(_visita('estacionamiento')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Visita registrada'), findsOneWidget);
  });

  testWidgets('7-8. un error de registro no bloquea la ficha y se informa', (tester) async {
    final repo = _RepoPendiente();
    final visits = VisitsController(repository: repo)..startSession('usuario-a');
    final cam = await _abrirEscaner(tester, await loadedDemoController(tester), visits);
    await _leer(tester, cam, 'estacionamiento');
    expect(_ficha, findsOneWidget);

    repo.registros.single.completeError(Exception('sin red'));
    await tester.pumpAndSettle();
    expect(_ficha, findsOneWidget);
    expect(
      find.text('No se pudo registrar la visita. No se pudo completar la operación. Inténtalo de nuevo.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('9. respuesta tardía tras cerrar sesión: sin datos ni aviso', (tester) async {
    final repo = _RepoPendiente();
    final visits = VisitsController(repository: repo)..startSession('usuario-a');
    final cam = await _abrirEscaner(tester, await loadedDemoController(tester), visits);
    await _leer(tester, cam, 'estacionamiento');

    await visits.endSession();
    repo.registros.single.complete(VisitRegistered(_visita('estacionamiento')));
    await tester.pumpAndSettle();
    expect(_aviso, findsNothing);
    expect(visits.lastRegistration, isNull);
    expect(visits.history, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('10. la sesión nueva no recibe visitas ni avisos de la anterior', (tester) async {
    final repo = _RepoPendiente();
    final visits = VisitsController(repository: repo)..startSession('usuario-a');
    final cam = await _abrirEscaner(tester, await loadedDemoController(tester), visits);
    await _leer(tester, cam, 'estacionamiento');

    await visits.endSession();
    visits.startSession('usuario-b');
    repo.registros.single.complete(const VisitRegistrationFailed(
        VisitFailure(VisitFailureReason.unknown)));
    await tester.pumpAndSettle();
    expect(_aviso, findsNothing);
    expect(visits.userId, 'usuario-b');
    expect(visits.lastRegistration, isNull);
    expect(visits.registrationError, isNull);
  });
}
