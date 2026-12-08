// Integración REAL con Supabase LOCAL (tests/sql/supabase_local.sh flutter).
// Se omite si no están CAMPUS_SB_API_URL / CAMPUS_SB_ANON_KEY (claves locales).
// Crea usuarios e instalaciones ficticios y borra solo esos datos al terminar.
import 'dart:io';
import 'dart:math';

import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/visits/data/supabase_visit_repository.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit_registration.dart';
import 'package:campus_upiit_mobile/features/visits/services/visits_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _api = Platform.environment['CAMPUS_SB_API_URL'];
final _anon = Platform.environment['CAMPUS_SB_ANON_KEY'];
const _db = 'supabase_db_campus_upiit';
const _kong = 'supabase_kong_campus_upiit';

String _sql(String q) {
  final r = Process.runSync('docker', ['exec', _db, 'psql', '-U', 'postgres', '-d', 'postgres',
      '-X', '-q', '-tA', '-v', 'ON_ERROR_STOP=1', '-c', q]);
  if (r.exitCode != 0) throw StateError('psql: ${r.stderr}');
  return (r.stdout as String).trim();
}

/// Una "instancia de la app": cliente, catálogo, repositorio y controlador propios.
class _App {
  _App(String api, String anon)
      : client = SupabaseClient(api, anon,
            authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit)) {
    places = PlacesController(client: client);
    visits = VisitsController(
      repository: SupabaseVisitRepository(
        client: client,
        currentUserId: () => client.auth.currentUser?.id,
        findPlace: places.findById,
        timeout: const Duration(seconds: 5),
      ),
      pageSize: 50,
    );
  }
  final SupabaseClient client;
  late final PlacesController places;
  late final VisitsController visits;

  Future<void> entrar(String correo, String clave) async {
    await client.auth.signInWithPassword(email: correo, password: clave);
    await places.refresh();
    visits.startSession(client.auth.currentUser!.id);
  }

  Future<void> salir() async {
    await visits.endSession();
    await client.auth.signOut();
  }

  Future<List<Visit>> historialCompleto() async {
    await visits.loadHistory();
    while (visits.hasMore) {
      final antes = visits.history.length;
      await visits.loadMore();
      expect(visits.history.length, greaterThan(antes), reason: 'loadMore no avanzó');
    }
    expect(visits.historyError, isNull);
    return visits.history;
  }

  Future<void> cerrar() async {
    visits.dispose();
    places.dispose();
    await client.dispose();
  }
}

void main() {
  final omitir = _api == null || _anon == null
      ? 'Requiere Supabase local (tests/sql/supabase_local.sh flutter)'
      : null;
  final sufijo = Random().nextInt(1 << 32).toRadixString(16);
  final clave = 'Prueba-$sufijo-Local!';
  String correo(String quien) => 'flutter-$quien-$sufijo@campus.test';
  final lugar1 = '11111111-${sufijo.padLeft(8, '0').substring(0, 4)}-4000-8000-000000000001';
  final lugar2 = '11111111-${sufijo.padLeft(8, '0').substring(0, 4)}-4000-8000-000000000002';
  late String idA, idB, idAdmin;

  setUpAll(() async {
    if (omitir != null) return;
    final uri = Uri.parse(_api!);
    expect(['127.0.0.1', 'localhost'], contains(uri.host), reason: 'solo Supabase local');
    _sql("insert into public.places (id, name, description, category, qr_code) values "
        "('$lugar1', 'Prueba local 1', '', 'laboratorio', 'flutter-$sufijo-1'), "
        "('$lugar2', 'Prueba local 2', '', 'laboratorio', 'flutter-$sufijo-2')");
    for (final quien in ['a', 'b', 'admin']) {
      final c = SupabaseClient(_api!, _anon!, authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit));
      final r = await c.auth.signUp(email: correo(quien), password: clave);
      final id = r.user!.id;
      if (quien == 'a') idA = id;
      if (quien == 'b') idB = id;
      if (quien == 'admin') idAdmin = id;
      await c.dispose();
    }
    _sql("update public.profiles set role = 'admin' where id = '$idAdmin'");
  });

  tearDownAll(() {
    if (omitir != null) return;
    Process.runSync('docker', ['start', _kong]);
    _sql("delete from auth.users where email like 'flutter-%-$sufijo@campus.test'; "
        "delete from public.places where id in ('$lugar1', '$lugar2')");
  });

  test('registro QR por RPC, duplicado, persistencia tras cerrar sesión y reiniciar', () async {
    final app = _App(_api!, _anon!);
    await app.entrar(correo('a'), clave);
    expect(app.places.findById(lugar1)?.name, 'Prueba local 1');

    final r1 = await app.visits.register(lugar1, VisitMethod.qr);
    final nueva = (r1 as VisitRegistered).visit;
    expect(nueva.isDemo, isFalse);
    expect(nueva.placeName, 'Prueba local 1');
    final enBase = _sql("select to_char(visited_at at time zone 'utc', 'YYYY-MM-DD\"T\"HH24:MI:SS.US') "
        "from public.visits where id = '${nueva.id}'");
    expect(nueva.visitedAt.toIso8601String(), startsWith(enBase.substring(0, 23)));

    final r2 = await app.visits.register(lugar1, VisitMethod.qr);
    expect((r2 as VisitDuplicate).existing.id, nueva.id);
    expect(_sql("select count(*) from public.visits where user_id = '$idA'"), '1');

    await app.salir();
    expect(app.visits.history, isEmpty);
    expect(_sql("select count(*) from public.visits where user_id = '$idA'"), '1',
        reason: 'cerrar sesión no borra visitas persistidas');
    await app.cerrar();

    final reinicio = _App(_api!, _anon!);
    await reinicio.entrar(correo('a'), clave);
    final historial = await reinicio.historialCompleto();
    expect(historial.map((v) => v.id), [nueva.id]);
    expect(historial.single.visitedAt, nueva.visitedAt);
    await reinicio.salir();
    await reinicio.cerrar();
  }, skip: omitir);

  test('más de 100 visitas con fechas repetidas: páginas de 50, cursor estable, sin duplicados', () async {
    // 120 visitas en grupos de 3 con el mismo visited_at (insertadas como propietario).
    _sql("insert into public.visits (user_id, place_id, method, visited_at) "
        "select '$idA', '$lugar2', 'qr', timestamptz '2026-11-01 10:00:00.123456+00' + (g / 3) * interval '1 minute' "
        "from generate_series(0, 119) g");
    final esperado = _sql("select string_agg(id::text, ',' order by visited_at desc, id desc) "
        "from public.visits where user_id = '$idA'").split(',');
    expect(esperado, hasLength(121));

    final app = _App(_api!, _anon!);
    await app.entrar(correo('a'), clave);
    final historial = await app.historialCompleto();
    expect(historial.map((v) => v.id).toList(), esperado);
    expect(historial.map((v) => v.id).toSet(), hasLength(121));
    expect(app.visits.hasMore, isFalse);
    await app.salir();
    await app.cerrar();
  }, skip: omitir);

  test('aislamiento: B no ve a A; el administrador solo ve su historial personal', () async {
    final b = _App(_api!, _anon!);
    await b.entrar(correo('b'), clave);
    expect(await b.historialCompleto(), isEmpty);
    expect((await b.visits.register(lugar1, VisitMethod.qr)), isA<VisitRegistered>());
    final deB = await b.historialCompleto();
    expect(deB.map((v) => v.userId).toSet(), {idB});
    await b.salir();
    await b.cerrar();

    final admin = _App(_api!, _anon!);
    await admin.entrar(correo('admin'), clave);
    expect(await admin.historialCompleto(), isEmpty, reason: 'RLS le permitiría ver todo');
    expect((await admin.visits.register(lugar2, VisitMethod.qr)), isA<VisitRegistered>());
    final deAdmin = await admin.historialCompleto();
    expect(deAdmin.map((v) => v.userId).toSet(), {idAdmin});
    expect(deAdmin, hasLength(1));
    // Como administrador, RLS sí le deja leer visitas ajenas sin el filtro propio.
    final todas = await admin.client.from('visits').select('id').inFilter('user_id', [idA, idB]);
    expect(todas, isNotEmpty);
    await admin.salir();
    await admin.cerrar();
  }, skip: omitir);

  test('instalación desactivada después del registro: se conserva la visita', () async {
    final app = _App(_api!, _anon!);
    await app.entrar(correo('b'), clave);
    _sql("update public.places set active = false where id = '$lugar1'");
    await app.places.refresh();
    expect(app.places.findById(lugar1), isNull);

    final historial = await app.historialCompleto();
    final visita = historial.singleWhere((v) => v.placeId == lugar1);
    expect(visita.place, isNull);
    expect(visita.placeName, Visit.unavailablePlaceName);
    final r = await app.visits.register(lugar1, VisitMethod.map);
    expect((r as VisitRegistrationFailed).failure.reason, VisitFailureReason.placeUnavailable);
    _sql("update public.places set active = true where id = '$lugar1'");
    await app.salir();
    await app.cerrar();
  }, skip: omitir);

  test('sin conexión: error de red sin recurrir a la demostración; se recupera al volver', () async {
    final app = _App(_api!, _anon!);
    await app.entrar(correo('b'), clave);
    final antes = _sql("select count(*) from public.visits where user_id = '$idB'");

    expect(Process.runSync('docker', ['stop', _kong]).exitCode, 0);
    try {
      final r = await app.visits.register(lugar2, VisitMethod.ar);
      expect((r as VisitRegistrationFailed).failure.reason, VisitFailureReason.network);
      await app.visits.loadHistory();
      expect(app.visits.historyError, isNotNull);
      expect(app.visits.history, isEmpty);
      expect(app.visits.repository, isA<SupabaseVisitRepository>());
    } finally {
      expect(Process.runSync('docker', ['start', _kong]).exitCode, 0);
    }
    expect(_sql("select count(*) from public.visits where user_id = '$idB'"), antes);

    // Kong tarda unos segundos en aceptar conexiones tras arrancar.
    VisitRegistration? r;
    for (var i = 0; i < 30; i++) {
      r = await app.visits.register(lugar2, VisitMethod.ar);
      if (r is! VisitRegistrationFailed) break;
      await Future<void>.delayed(const Duration(seconds: 1));
    }
    expect(r, isA<VisitRegistered>());
    await app.visits.retry();
    expect(app.visits.historyError, isNull);
    expect(app.visits.history.map((v) => v.method), contains(VisitMethod.ar));
    await app.salir();
    await app.cerrar();
  }, skip: omitir, timeout: const Timeout(Duration(minutes: 2)));
}
