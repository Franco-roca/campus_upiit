import 'dart:async';

import 'package:campus_upiit_mobile/features/visits/data/visit_repository.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit_registration.dart';
import 'package:campus_upiit_mobile/features/visits/services/visits_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'visits_test_helpers.dart';

Visit _visita(String id, {int minuto = 0}) => Visit(
  id: id,
  placeId: 'lab',
  method: VisitMethod.qr,
  visitedAt: DateTime.utc(2026, 12, 7, 15, minuto),
  isDemo: true,
);

/// Repositorio controlado por la prueba: cada llamada queda pendiente hasta
/// que se completa su [Completer].
class _RepoSimulado implements VisitRepository {
  final registros = <Completer<VisitRegistration>>[];
  final consultas = <Completer<VisitHistoryResult>>[];
  final cursores = <Visit?>[];
  int limpiezas = 0;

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
  Future<VisitHistoryResult> fetchHistory({int limit = 20, Visit? after}) {
    cursores.add(after);
    final c = Completer<VisitHistoryResult>();
    consultas.add(c);
    return c.future;
  }

  @override
  Future<void> clearLocalData() async => limpiezas++;
}

/// Lanza de forma síncrona (sin devolver un Future).
class _RepoQueLanza implements VisitRepository {
  @override
  Future<VisitRegistration> registerVisit({
    required String placeId,
    required VisitMethod method,
  }) => throw StateError('fallo síncrono');

  @override
  Future<VisitHistoryResult> fetchHistory({int limit = 20, Visit? after}) =>
      throw StateError('fallo síncrono');

  @override
  Future<void> clearLocalData() async {}
}

void main() {
  late _RepoSimulado repo;
  late VisitsController c;
  late int avisos;

  setUp(() {
    repo = _RepoSimulado();
    c = VisitsController(repository: repo, pageSize: 2)
      ..startSession('usuario-a');
    avisos = 0;
    c.addListener(() => avisos++);
  });
  tearDown(() => c.dispose());

  Future<void> cargarHistorial(List<Visit> visitas, {bool hasMore = false}) async {
    final f = c.loadHistory();
    repo.consultas.last.complete(VisitHistoryResult(visitas, hasMore: hasMore));
    await f;
  }

  test('estados de carga del historial', () async {
    expect(c.hasLoaded, isFalse);
    final f = c.loadHistory();
    expect(c.isLoading, isTrue);
    repo.consultas.single.complete(
        VisitHistoryResult([_visita('v2', minuto: 2), _visita('v1')], hasMore: true));
    await f;
    expect(c.isLoading, isFalse);
    expect(c.hasLoaded, isTrue);
    expect(c.history.map((v) => v.id), ['v2', 'v1']);
    expect(c.hasMore, isTrue);
  });

  test('paginación: loadMore usa la última visita como cursor', () async {
    await cargarHistorial([_visita('v3', minuto: 3), _visita('v2', minuto: 2)],
        hasMore: true);
    final f = c.loadMore();
    expect(c.isLoadingMore, isTrue);
    expect(repo.cursores.last?.id, 'v2');
    repo.consultas.last.complete(VisitHistoryResult([_visita('v1')], hasMore: false));
    await f;
    expect(c.history.map((v) => v.id), ['v3', 'v2', 'v1']);
    expect(c.hasMore, isFalse);
  });

  test('registro satisfactorio: estado y visita al inicio del historial', () async {
    await cargarHistorial([_visita('v1')]);
    final f = c.register('lab', VisitMethod.qr);
    expect(c.isRegistering, isTrue);
    repo.registros.single.complete(VisitRegistered(_visita('v2', minuto: 5)));
    final r = await f;
    expect(r, isA<VisitRegistered>());
    expect(c.isRegistering, isFalse);
    expect(c.lastRegistration, same(r));
    expect(c.registrationError, isNull);
    expect(c.history.map((v) => v.id), ['v2', 'v1']);
  });

  test('duplicado: se informa y no altera el historial', () async {
    await cargarHistorial([_visita('v1')]);
    final f = c.register('lab', VisitMethod.qr);
    repo.registros.single.complete(VisitDuplicate(_visita('v1')));
    expect(await f, isA<VisitDuplicate>());
    expect(c.lastRegistration, isA<VisitDuplicate>());
    expect(c.registrationError, isNull);
    expect(c.history.map((v) => v.id), ['v1']);
  });

  test('error de registro: resultado fallido, nunca una visita', () async {
    await cargarHistorial([]);
    final f1 = c.register('cerrado', VisitMethod.qr);
    repo.registros.last.complete(const VisitRegistrationFailed(
        VisitFailure(VisitFailureReason.placeUnavailable)));
    expect(await f1, isA<VisitRegistrationFailed>());
    expect(c.registrationError, 'Esta instalación no está disponible.');

    // Una excepción inesperada del repositorio tampoco escapa ni se registra.
    final f2 = c.register('lab', VisitMethod.qr);
    repo.registros.last.completeError(Exception('sin red'));
    final r = await f2;
    expect((r as VisitRegistrationFailed).failure.reason, VisitFailureReason.unknown);
    expect(c.isRegistering, isFalse);
    expect(c.history, isEmpty);
  });

  test('sin sesión no llama al repositorio', () async {
    await c.endSession();
    final r = await c.register('lab', VisitMethod.qr);
    expect((r as VisitRegistrationFailed).failure.reason,
        VisitFailureReason.notAuthenticated);
    expect(repo.registros, isEmpty);
  });

  test('error del historial y reintento', () async {
    final f = c.loadHistory();
    repo.consultas.last.completeError(const VisitFailure(VisitFailureReason.unknown));
    await f;
    expect(c.historyError, isNotNull);
    expect(c.isLoading, isFalse);

    final g = c.retry();
    expect(c.historyError, isNull);
    repo.consultas.last.complete(VisitHistoryResult([_visita('v1')], hasMore: false));
    await g;
    expect(c.history.single.id, 'v1');
  });

  test('error al paginar conserva lo cargado y el reintento continúa', () async {
    await cargarHistorial([_visita('v2', minuto: 2)], hasMore: true);
    final f = c.loadMore();
    repo.consultas.last.completeError(Exception('sin red'));
    await f;
    expect(c.historyError, isNotNull);
    expect(c.history.single.id, 'v2');

    final g = c.retry();
    expect(repo.cursores.last?.id, 'v2');
    repo.consultas.last.complete(VisitHistoryResult([_visita('v1')], hasMore: false));
    await g;
    expect(c.history.map((v) => v.id), ['v2', 'v1']);
  });

  test('regresión: recargar mientras se pide otra página descarta esa página', () async {
    await cargarHistorial([_visita('v3', minuto: 3), _visita('v2', minuto: 2)], hasMore: true);
    final mas = c.loadMore();
    final recarga = c.loadHistory();
    expect(c.isLoadingMore, isFalse);
    repo.consultas.last.complete(
        VisitHistoryResult([_visita('v4', minuto: 4), _visita('v3', minuto: 3)], hasMore: true));
    await recarga;
    repo.consultas[1].complete(VisitHistoryResult([_visita('v1')], hasMore: false));
    await mas;
    expect(c.history.map((v) => v.id), ['v4', 'v3'], reason: 'sin la página anterior obsoleta');
    expect(c.hasMore, isTrue);
    expect(c.isLoadingMore, isFalse);
  });

  test('regresión: reintentar tras fallar la recarga repite la primera página', () async {
    await cargarHistorial([_visita('v2', minuto: 2)], hasMore: true);
    final recarga = c.loadHistory();
    repo.consultas.last.completeError(Exception('sin red'));
    await recarga;
    expect(c.historyError, isNotNull);
    final r = c.retry();
    expect(repo.cursores.last, isNull, reason: 'primera página, no loadMore');
    repo.consultas.last.complete(VisitHistoryResult([_visita('v2', minuto: 2)], hasMore: false));
    await r;
    expect(c.historyError, isNull);
  });

  test('cierre de sesión limpia estado y datos locales', () async {
    await cargarHistorial([_visita('v1')]);
    final f = c.register('lab', VisitMethod.qr);
    repo.registros.last.complete(const VisitRegistrationFailed(
        VisitFailure(VisitFailureReason.unknown)));
    await f;
    await c.endSession();
    expect(c.userId, isNull);
    expect(c.history, isEmpty);
    expect(c.hasLoaded, isFalse);
    expect(c.lastRegistration, isNull);
    expect(c.registrationError, isNull);
    expect(repo.limpiezas, 1);
  });

  test('respuestas tardías tras cerrar sesión no restauran nada', () async {
    final historial = c.loadHistory();
    final registro = c.register('lab', VisitMethod.qr);
    await c.endSession();
    final avisosTrasCierre = avisos;

    repo.consultas.single.complete(VisitHistoryResult([_visita('v1')], hasMore: false));
    repo.registros.single.complete(VisitRegistered(_visita('v1')));
    await historial;
    expect(await registro, isNull, reason: 'el llamador no debe avisar');

    expect(c.history, isEmpty);
    expect(c.lastRegistration, isNull);
    expect(c.isLoading, isFalse);
    expect(c.isRegistering, isFalse);
    expect(avisos, avisosTrasCierre, reason: 'sin notificaciones de la sesión anterior');
  });

  test('error tardío tras cerrar sesión no aparece', () async {
    final historial = c.loadHistory();
    await c.endSession();
    repo.consultas.single.completeError(Exception('sin red'));
    await historial;
    expect(c.historyError, isNull);
  });

  test('cambio de usuario descarta las respuestas del anterior', () async {
    final viejo = c.loadHistory();
    c.startSession('usuario-b');
    expect(c.userId, 'usuario-b');
    expect(c.isLoading, isFalse);

    final nuevo = c.loadHistory();
    repo.consultas[1].complete(VisitHistoryResult([_visita('b1')], hasMore: false));
    await nuevo;
    repo.consultas[0].complete(VisitHistoryResult([_visita('a1')], hasMore: false));
    await viejo;
    expect(c.history.map((v) => v.id), ['b1']);
  });

  test('register no deja errores asíncronos sin manejar, ni con fallo síncrono del repositorio', () async {
    final errores = <Object>[];
    VisitRegistration? r;
    await runZonedGuarded(() async {
      final vc = VisitsController(repository: _RepoQueLanza())..startSession('a');
      r = await vc.register('lab', VisitMethod.qr);
      expect(vc.isRegistering, isFalse);
    }, (e, _) => errores.add(e));
    expect(errores, isEmpty);
    expect((r as VisitRegistrationFailed).failure.reason, VisitFailureReason.unknown);
  });

  test('una sesión iniciada mientras la limpieza anterior sigue pendiente conserva sus datos', () async {
    final e = EntornoDemo();
    final vc = VisitsController(repository: e.repo)..startSession('usuario-a');
    addTearDown(vc.dispose);
    await vc.register('lab', VisitMethod.qr);

    final limpieza = vc.endSession(); // sin esperar
    e.usuario = 'usuario-b';
    vc.startSession('usuario-b');
    expect(await vc.register('aula', VisitMethod.qr), isA<VisitRegistered>());
    await limpieza;

    await vc.loadHistory();
    expect(vc.history.single.placeId, 'aula');
  });

  test('integración con el repositorio de demostración: sin contaminación entre sesiones', () async {
    final e = EntornoDemo();
    final vc = VisitsController(repository: e.repo)..startSession('usuario-a');
    addTearDown(vc.dispose);

    expect(await vc.register('lab', VisitMethod.qr), isA<VisitRegistered>());
    expect(await vc.register('lab', VisitMethod.qr), isA<VisitDuplicate>());
    await vc.loadHistory();
    expect(vc.history, hasLength(1));

    // Cambio directo de usuario (sin cierre): B no ve las visitas de A.
    e.usuario = 'usuario-b';
    vc.startSession('usuario-b');
    await vc.loadHistory();
    expect(vc.history, isEmpty);

    // Cierre de sesión: los datos de demostración desaparecen para todos.
    await vc.endSession();
    e.usuario = 'usuario-a';
    vc.startSession('usuario-a');
    await vc.loadHistory();
    expect(vc.history, isEmpty);
  });
}
