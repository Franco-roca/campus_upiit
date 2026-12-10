// Historial de visitas: pantalla real con VisitsController y PlacesController
// compartidos. Las lecturas QR usan la cámara SIMULADA (FakeCameraBackend).
import 'dart:async';

import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/core/theme/theme_controller.dart';
import 'package:campus_upiit_mobile/core/utils/date_formatter.dart';
import 'package:campus_upiit_mobile/features/auth/services/auth_controller.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/place_detail_page.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/map/pages/qr_scanner_page.dart';
import 'package:campus_upiit_mobile/features/profile/pages/profile_page.dart';
import 'package:campus_upiit_mobile/features/visits/data/demo_visit_repository.dart';
import 'package:campus_upiit_mobile/features/visits/data/visit_repository.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit_registration.dart';
import 'package:campus_upiit_mobile/features/visits/pages/visit_history_page.dart';
import 'package:campus_upiit_mobile/features/visits/services/qr_visit_callback.dart';
import 'package:campus_upiit_mobile/features/visits/services/visits_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../map/map_test_helpers.dart';
import '../qr/qr_test_helpers.dart';

const String _estacionamiento = 'local-place-01';
const String _entrada = 'local-place-02';

final Finder _loader = find.byType(CircularProgressIndicator);
final Finder _cargarMas = find.byKey(const ValueKey<String>('visits-load-more'));
final Finder _demo = find.byKey(const ValueKey<String>('visits-demo-notice'));

/// Catálogo de demostración + repositorio de visitas en memoria con reloj simulado.
class _Demo {
  _Demo(this.places, {int pageSize = 50}) {
    repo = DemoVisitRepository(
      currentUserId: () => usuario,
      findPlace: places.findById,
      clock: () => ahora,
    );
    visits = VisitsController(repository: repo, pageSize: pageSize)
      ..startSession('usuario-a');
  }

  final PlacesController places;
  late final DemoVisitRepository repo;
  late final VisitsController visits;
  String? usuario = 'usuario-a';
  DateTime ahora = DateTime(2026, 12, 7, 10, 5); // hora local

  Future<void> registrar(String placeId, {Duration avance = const Duration(minutes: 1)}) async {
    await repo.registerVisit(placeId: placeId, method: VisitMethod.qr);
    ahora = ahora.add(avance);
  }
}

/// Repositorio controlado por la prueba (respuestas pendientes o con error).
class _RepoControlado implements VisitRepository {
  final consultas = <Completer<VisitHistoryResult>>[];

  @override
  Future<VisitRegistration> registerVisit({required String placeId, required VisitMethod method}) =>
      throw UnimplementedError();

  @override
  Future<VisitHistoryResult> fetchHistory({int limit = 20, Visit? after}) {
    final c = Completer<VisitHistoryResult>();
    consultas.add(c);
    return c.future;
  }

  @override
  Future<void> clearLocalData() async {}
}

Visit _visita(int n, String placeId) => Visit(
  id: 'v${n.toString().padLeft(3, '0')}',
  placeId: placeId,
  method: VisitMethod.qr,
  visitedAt: DateTime(2026, 12, 7, 10).subtract(Duration(minutes: n)),
);

Map<String, dynamic> _fila(String id, String name) => <String, dynamic>{
  'id': id,
  'name': name,
  'description': '',
  'category': 'laboratorio',
  'qr_code': id,
  'active': true,
  'created_at': '2026-12-01T00:00:00Z',
};

/// Abre el historial desde una pantalla base, como lo hace el perfil.
Future<void> _abrir(
  WidgetTester tester,
  VisitsController? visits,
  PlacesController places, {
  bool settle = true,
}) async {
  await setPhoneSize(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => VisitHistoryPage(visitsController: visits, placesController: places),
              ),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _cerrar(WidgetTester tester) async {
  await tester.pageBack();
  await tester.pumpAndSettle();
}

double _y(WidgetTester tester, String visitId) =>
    tester.getTopLeft(find.byKey(ValueKey<String>('visit-$visitId'))).dy;

void main() {
  testWidgets('1. historial vacío en modo demostración', (tester) async {
    final d = _Demo(await loadedDemoController(tester));
    await _abrir(tester, d.visits, d.places);
    expect(find.text('Sin visitas registradas'), findsOneWidget);
    expect(_demo, findsOneWidget);
    expect(_loader, findsNothing);
  });

  testWidgets('2. carga inicial: indicador hasta que responde el repositorio', (tester) async {
    final repo = _RepoControlado();
    final visits = VisitsController(repository: repo)..startSession('a');
    await _abrir(tester, visits, await loadedDemoController(tester), settle: false);
    expect(_loader, findsOneWidget);
    expect(find.text('Sin visitas registradas'), findsNothing, reason: 'cargando no es vacío');

    repo.consultas.single.complete(const VisitHistoryResult(<Visit>[], hasMore: false));
    await tester.pumpAndSettle();
    expect(_loader, findsNothing);
    expect(find.text('Sin visitas registradas'), findsOneWidget);
  });

  testWidgets('3, 6. instalación, fecha y hora local, método y aviso de demostración', (tester) async {
    final d = _Demo(await loadedDemoController(tester));
    await d.registrar(_estacionamiento);
    await _abrir(tester, d.visits, d.places);

    expect(find.text('Estacionamiento'), findsOneWidget);
    expect(find.text('7 de diciembre de 2026'), findsOneWidget);
    expect(find.text('Código QR · 10:05'), findsOneWidget);
    expect(find.byIcon(Icons.qr_code_scanner_rounded), findsOneWidget);
    expect(find.text('1 visita registrada'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('visits-end')), findsOneWidget);
    expect(_demo, findsOneWidget);
  });

  testWidgets('4-5. orden descendente, agrupado por día y estable con fechas iguales', (tester) async {
    final d = _Demo(await loadedDemoController(tester));
    d.ahora = DateTime(2026, 12, 6, 18);
    await d.registrar(_estacionamiento, avance: const Duration(hours: 16)); // 000001, día 6
    await d.registrar(_estacionamiento, avance: Duration.zero); // 000002, día 7 10:00
    await d.registrar(_entrada, avance: Duration.zero); // 000003, misma hora
    await _abrir(tester, d.visits, d.places);

    expect(_y(tester, 'demo-visit-000003'), lessThan(_y(tester, 'demo-visit-000002')));
    expect(_y(tester, 'demo-visit-000002'), lessThan(_y(tester, 'demo-visit-000001')));
    final dia7 = tester.getTopLeft(find.text('7 de diciembre de 2026')).dy;
    final dia6 = tester.getTopLeft(find.text('6 de diciembre de 2026')).dy;
    expect(dia7, lessThan(_y(tester, 'demo-visit-000003')));
    expect(dia6, greaterThan(_y(tester, 'demo-visit-000002')));
    expect(dia6, lessThan(_y(tester, 'demo-visit-000001')));

    // Al actualizar el orden no cambia.
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(_y(tester, 'demo-visit-000003'), lessThan(_y(tester, 'demo-visit-000002')));
  });

  testWidgets('7. tocar una visita abre la ficha compartida del catálogo', (tester) async {
    final d = _Demo(await loadedDemoController(tester));
    await d.registrar(_estacionamiento);
    await _abrir(tester, d.visits, d.places);
    await tester.tap(find.text('Estacionamiento'));
    await tester.pumpAndSettle();

    final ficha = tester.widget<PlaceDetailPage>(find.byType(PlaceDetailPage));
    expect(identical(ficha.controller, d.places), isTrue);
    expect(ficha.initialPlace.id, _estacionamiento);
  });

  testWidgets('8. instalación que deja de estar visible: se conserva la visita sin abrir ficha', (tester) async {
    final filas = <Map<String, dynamic>>[_fila('lab', 'Laboratorio'), _fila('aula', 'Aula 1')];
    final places = PlacesController(placesQuery: () async => List.of(filas));
    await places.refresh();
    final d = _Demo(places);
    await d.registrar('lab');
    filas.removeAt(0); // desactivada: RLS ya no la devuelve
    await places.refresh();
    await _abrir(tester, d.visits, places);

    expect(find.text('Instalación no disponible'), findsOneWidget);
    expect(find.text('Código QR · 10:05'), findsOneWidget);
    expect(find.text('7 de diciembre de 2026'), findsOneWidget);
    await tester.tap(find.text('Instalación no disponible'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaceDetailPage), findsNothing);
  });

  testWidgets('8. catálogo sin cargar: no se confunde con instalación eliminada', (tester) async {
    final cargado = await loadedDemoController(tester);
    final d = _Demo(cargado);
    await d.registrar(_estacionamiento);
    final sinCargar = PlacesController(); // nunca cargado
    await _abrir(tester, d.visits, sinCargar);

    expect(find.text('Instalación no disponible'), findsNothing);
    expect(find.text('Estacionamiento'), findsOneWidget, reason: 'nombre del registro');
    expect(find.text('Catálogo de instalaciones no disponible por ahora'), findsOneWidget);
    await tester.tap(find.text('Estacionamiento'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaceDetailPage), findsNothing);
    expect(find.textContaining('todavía no está disponible'), findsOneWidget);
  });

  testWidgets('9-10. más de 50 visitas: páginas de 50, Cargar más, sin duplicados y fin', (tester) async {
    final d = _Demo(await loadedDemoController(tester));
    expect(d.visits.pageSize, 50);
    for (var i = 0; i < 120; i++) {
      await d.registrar(i.isEven ? _estacionamiento : _entrada);
    }
    await _abrir(tester, d.visits, d.places);
    expect(find.text('Mostrando las 50 visitas más recientes'), findsOneWidget);

    for (final esperado in <int>[100, 120]) {
      await tester.scrollUntilVisible(_cargarMas, 600);
      await tester.tap(_cargarMas);
      await tester.pumpAndSettle();
      expect(d.visits.history, hasLength(esperado));
    }
    final ids = d.visits.history.map((v) => v.id).toList();
    expect(ids.toSet(), hasLength(120));
    final ordenadas = [...d.visits.history]..sort((a, b) => b.visitedAt.compareTo(a.visitedAt));
    expect(ids, ordenadas.map((v) => v.id).toList());

    await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('visits-end')), 600);
    expect(_cargarMas, findsNothing);
    await tester.scrollUntilVisible(find.byKey(const ValueKey<String>('visits-count')), -3000);
    expect(find.text('120 visitas registradas'), findsOneWidget);
  });

  testWidgets('11. error de carga inicial y reintento', (tester) async {
    final repo = _RepoControlado();
    final visits = VisitsController(repository: repo)..startSession('a');
    await _abrir(tester, visits, await loadedDemoController(tester), settle: false);
    repo.consultas.last.completeError(Exception('sin red'));
    await tester.pumpAndSettle();
    expect(find.text('No pudimos cargar tu historial'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    repo.consultas.last.complete(VisitHistoryResult(<Visit>[_visita(1, _estacionamiento)], hasMore: false));
    await tester.pumpAndSettle();
    expect(find.text('No pudimos cargar tu historial'), findsNothing);
    expect(find.text('Estacionamiento'), findsOneWidget);
  });

  testWidgets('12. error al cargar otra página: conserva lo anterior y reintenta esa página', (tester) async {
    final repo = _RepoControlado();
    final visits = VisitsController(repository: repo, pageSize: 2)..startSession('a');
    await _abrir(tester, visits, await loadedDemoController(tester), settle: false);
    repo.consultas.last.complete(VisitHistoryResult(
      <Visit>[_visita(1, _estacionamiento), _visita(2, _entrada)], hasMore: true));
    await tester.pumpAndSettle();

    await tester.tap(_cargarMas);
    await tester.pump();
    repo.consultas.last.completeError(Exception('sin red'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('visit-v001')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('visit-v002')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('visits-retry')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('visits-retry')));
    await tester.pump();
    expect(repo.consultas, hasLength(3));
    repo.consultas.last.complete(VisitHistoryResult(<Visit>[_visita(3, _estacionamiento)], hasMore: false));
    await tester.pumpAndSettle();
    expect(visits.history.map((v) => v.id), <String>['v001', 'v002', 'v003']);
  });

  testWidgets('13. al volver a abrir aparecen las visitas registradas después', (tester) async {
    final d = _Demo(await loadedDemoController(tester));
    await _abrir(tester, d.visits, d.places);
    expect(find.text('Sin visitas registradas'), findsOneWidget);
    await _cerrar(tester);

    await d.visits.register(_estacionamiento, VisitMethod.qr);
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Estacionamiento'), findsOneWidget);
  });

  testWidgets('14. aislamiento entre sesiones: la nueva no ve visitas anteriores', (tester) async {
    final d = _Demo(await loadedDemoController(tester));
    await d.registrar(_estacionamiento);
    await _abrir(tester, d.visits, d.places);
    expect(find.text('Estacionamiento'), findsOneWidget);
    await _cerrar(tester);

    await d.visits.endSession();
    d.usuario = 'usuario-b';
    d.visits.startSession('usuario-b');
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Estacionamiento'), findsNothing);
    expect(find.text('Sin visitas registradas'), findsOneWidget);
  });

  testWidgets('15. respuestas tardías tras cerrar la pantalla o la sesión', (tester) async {
    final repo = _RepoControlado();
    final visits = VisitsController(repository: repo)..startSession('a');
    final places = await loadedDemoController(tester);

    // Pantalla cerrada antes de la respuesta: sin excepciones y el controlador sigue vivo.
    await _abrir(tester, visits, places, settle: false);
    await _cerrar(tester);
    repo.consultas.single.complete(VisitHistoryResult(<Visit>[_visita(1, _estacionamiento)], hasMore: false));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(visits.history, hasLength(1));
    visits.addListener(() {}); // lanzaría si la pantalla lo hubiera destruido

    // Sesión cerrada con la consulta pendiente: no se restaura nada.
    await tester.tap(find.text('abrir'));
    await tester.pump();
    await visits.endSession();
    repo.consultas.last.complete(VisitHistoryResult(<Visit>[_visita(2, _estacionamiento)], hasMore: false));
    await tester.pump(const Duration(milliseconds: 400));
    expect(visits.history, isEmpty);
    expect(find.byKey(const ValueKey<String>('visit-v002')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('15. los rebuilds no repiten la consulta', (tester) async {
    final repo = _RepoControlado();
    final visits = VisitsController(repository: repo)..startSession('a');
    final places = await loadedDemoController(tester);
    await _abrir(tester, visits, places, settle: false);
    repo.consultas.single.complete(const VisitHistoryResult(<Visit>[], hasMore: false));
    await tester.pumpAndSettle();
    places.setQuery('lab'); // notifica al catálogo y reconstruye la lista
    await tester.pumpAndSettle();
    expect(repo.consultas, hasLength(1));
  });

  testWidgets('16. modo conectado sin repositorio: aviso informativo, sin datos ni vacío', (tester) async {
    await _abrir(tester, null, await loadedDemoController(tester));
    expect(find.text('Historial no disponible todavía'), findsOneWidget);
    expect(find.text('Sin visitas registradas'), findsNothing);
    expect(_demo, findsNothing);
  });

  testWidgets('17. QR válido (cámara simulada) → ficha → perfil → historial → ficha', (tester) async {
    await setPhoneSize(tester);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final preferences = AppPreferencesController();
    await preferences.load();
    final auth = AuthController();
    await auth.initialize();
    // El modo demostración simula 280 ms de red: hay que avanzar el reloj de prueba.
    final acceso = auth.signIn(email: 'visitante@campus.test', password: 'password123');
    await tester.pump(const Duration(milliseconds: 300));
    await acceso;
    final places = await loadedDemoController(tester);
    final repo = DemoVisitRepository(currentUserId: () => auth.profile?.id, findPlace: places.findById);
    final visits = VisitsController(repository: repo, pageSize: 50)..startSession(auth.profile!.id);
    final cam = FakeCameraBackend();

    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: Column(children: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => QrScannerPage(
                  placesController: places,
                  cameraBackendFactory: () => cam,
                  onPlaceIdentified: qrVisitCallback(visits, context),
                ),
              )),
              child: const Text('escanear'),
            ),
            Expanded(
              child: ProfilePage(
                authController: auth,
                preferencesController: preferences,
                placesController: places,
                visitsController: visits,
              ),
            ),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('escanear'));
    await tester.pumpAndSettle();
    cam.emit('estacionamiento');
    await tester.pumpAndSettle();
    expect(find.byType(PlaceDetailPage), findsOneWidget);
    expect(find.text('Visita registrada: Estacionamiento'), findsOneWidget);
    await tester.pageBack(); // ficha
    await tester.pumpAndSettle();
    await tester.pageBack(); // escáner
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Historial de visitas'), 120);
    await tester.tap(find.text('Historial de visitas'));
    await tester.pumpAndSettle();
    expect(find.byType(VisitHistoryPage), findsOneWidget);
    expect(find.text('Estacionamiento'), findsOneWidget);
    expect(find.text('Código QR · ${CampusDateFormatter.formatTime(visits.history.single.visitedAt)}'), findsOneWidget);

    await tester.tap(find.text('Estacionamiento'));
    await tester.pumpAndSettle();
    expect(tester.widget<PlaceDetailPage>(find.byType(PlaceDetailPage)).initialPlace.qrCode, 'estacionamiento');
  });
}
