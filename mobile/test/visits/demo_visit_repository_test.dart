import 'dart:io';

import 'package:campus_upiit_mobile/features/visits/data/demo_visit_repository.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit_registration.dart';
import 'package:flutter_test/flutter_test.dart';

import 'visits_test_helpers.dart';

Future<VisitRegistration> _registrar(
  EntornoDemo e,
  String placeId, [
  VisitMethod method = VisitMethod.qr,
]) => e.repo.registerVisit(placeId: placeId, method: method);

VisitFailureReason? _motivo(VisitRegistration r) =>
    r is VisitRegistrationFailed ? r.failure.reason : null;

class _ContadorHttp extends HttpOverrides {
  int clientes = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clientes++;
    throw StateError('El modo demostración no debe abrir conexiones');
  }
}

void main() {
  late EntornoDemo e;
  setUp(() => e = EntornoDemo());

  test('registro válido: visita de demostración con fecha del reloj', () async {
    final r = await _registrar(e, 'lab');
    expect(r, isA<VisitRegistered>());
    final v = (r as VisitRegistered).visit;
    expect(v.isDemo, isTrue);
    expect(v.id, startsWith(DemoVisitRepository.idPrefix));
    expect(v.userId, 'usuario-a');
    expect(v.placeId, 'lab');
    expect(v.method, VisitMethod.qr);
    expect(v.visitedAt, DateTime.utc(2026, 12, 7, 15));
    expect(v.placeName, 'Lugar lab');
  });

  test('instalación inexistente o inactiva: error, sin registro', () async {
    expect(_motivo(await _registrar(e, 'no-existe')),
        VisitFailureReason.placeUnavailable);
    expect(_motivo(await _registrar(e, 'cerrado')),
        VisitFailureReason.placeUnavailable);
    expect((await e.repo.fetchHistory()).visits, isEmpty);
  });

  test('sin sesión: error al registrar y al consultar', () async {
    e.usuario = null;
    expect(_motivo(await _registrar(e, 'lab')),
        VisitFailureReason.notAuthenticated);
    expect(
      e.repo.fetchHistory(),
      throwsA(isA<VisitFailure>().having(
          (f) => f.reason, 'reason', VisitFailureReason.notAuthenticated)),
    );
  });

  test('duplicado antes de 30 s devuelve la visita existente', () async {
    final primera = (await _registrar(e, 'lab')) as VisitRegistered;
    e.avanzar(const Duration(seconds: 29, milliseconds: 999));
    final r = await _registrar(e, 'lab');
    expect(r, isA<VisitDuplicate>());
    expect((r as VisitDuplicate).existing.id, primera.visit.id);
    expect((await e.repo.fetchHistory()).visits, hasLength(1));
  });

  test('a los 30 s exactos se permite un registro nuevo', () async {
    await _registrar(e, 'lab');
    e.avanzar(const Duration(seconds: 30));
    expect(await _registrar(e, 'lab'), isA<VisitRegistered>());
    expect((await e.repo.fetchHistory()).visits, hasLength(2));
  });

  test('la ventana es por usuario, lugar y método', () async {
    expect(await _registrar(e, 'lab'), isA<VisitRegistered>());
    expect(await _registrar(e, 'aula'), isA<VisitRegistered>(),
        reason: 'otro lugar');
    expect(await _registrar(e, 'lab', VisitMethod.map), isA<VisitRegistered>(),
        reason: 'otro método');
    e.usuario = 'usuario-b';
    expect(await _registrar(e, 'lab'), isA<VisitRegistered>(),
        reason: 'otro usuario');
  });

  test('solicitudes concurrentes: un solo registro', () async {
    final rs = await Future.wait(
        List.generate(5, (_) => _registrar(e, 'lab')));
    expect(rs.whereType<VisitRegistered>(), hasLength(1));
    expect(rs.whereType<VisitDuplicate>(), hasLength(4));
    expect((await e.repo.fetchHistory()).visits, hasLength(1));
  });

  test('orden cronológico descendente, desempate por id', () async {
    await _registrar(e, 'lab');
    await _registrar(e, 'aula'); // mismo instante que la anterior
    e.avanzar(const Duration(minutes: 1));
    await _registrar(e, 'lab', VisitMethod.map);
    final ids = (await e.repo.fetchHistory()).visits.map((v) => v.id).toList();
    expect(ids, <String>['demo-visit-000003', 'demo-visit-000002', 'demo-visit-000001']);
  });

  test('paginación por cursor sin repetir ni omitir', () async {
    for (var i = 0; i < 5; i++) {
      await _registrar(e, i.isEven ? 'lab' : 'aula');
      e.avanzar(const Duration(minutes: 1));
    }
    final p1 = await e.repo.fetchHistory(limit: 2);
    final p2 = await e.repo.fetchHistory(limit: 2, after: p1.visits.last);
    final p3 = await e.repo.fetchHistory(limit: 2, after: p2.visits.last);
    expect([p1.hasMore, p2.hasMore, p3.hasMore], [true, true, false]);
    final todas = [...p1.visits, ...p2.visits, ...p3.visits];
    expect(todas.map((v) => v.id).toSet(), hasLength(5));
    expect(todas, (await e.repo.fetchHistory(limit: 10)).visits);
  });

  test('cada usuario solo ve sus visitas', () async {
    await _registrar(e, 'lab');
    e.usuario = 'usuario-b';
    expect((await e.repo.fetchHistory()).visits, isEmpty);
    await _registrar(e, 'aula');
    expect((await e.repo.fetchHistory()).visits.single.placeId, 'aula');
    e.usuario = 'usuario-a';
    expect((await e.repo.fetchHistory()).visits.single.placeId, 'lab');
  });

  test('historial: un lugar desactivado después se muestra no disponible', () async {
    await _registrar(e, 'lab');
    e.catalogo['lab'] = lugar('lab', active: false);
    final v = (await e.repo.fetchHistory()).visits.single;
    expect(v.placeName, 'Instalación no disponible');
  });

  test('clearLocalData borra todo lo de demostración', () async {
    await _registrar(e, 'lab');
    e.usuario = 'usuario-b';
    await _registrar(e, 'lab');
    await e.repo.clearLocalData();
    expect((await e.repo.fetchHistory()).visits, isEmpty);
    e.usuario = 'usuario-a';
    expect((await e.repo.fetchHistory()).visits, isEmpty);
  });

  test('no abre conexiones de red ni depende de Supabase', () async {
    final http = _ContadorHttp();
    await HttpOverrides.runZoned(() async {
      await _registrar(e, 'lab');
      await e.repo.fetchHistory();
      await e.repo.clearLocalData();
    }, createHttpClient: http.createHttpClient);
    expect(http.clientes, 0);

    final fuente = File('lib/features/visits/data/demo_visit_repository.dart')
        .readAsStringSync();
    expect(fuente, isNot(matches(RegExp(r"import '(package:(supabase|http)|dart:io)"))));
  });
}
