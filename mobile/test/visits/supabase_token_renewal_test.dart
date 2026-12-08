// Renovación REAL del token en SupabaseVisitRepository contra Supabase LOCAL
// con jwt_expiry corto (tests/sql/supabase_local.sh renovacion). Se omite sin
// CAMPUS_SB_JWT_CORTO. Usuarios e instalación ficticios, borrados al final.
import 'dart:io';
import 'dart:math';

import 'package:campus_upiit_mobile/features/visits/data/supabase_visit_repository.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit_registration.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _api = Platform.environment['CAMPUS_SB_API_URL'];
final _anon = Platform.environment['CAMPUS_SB_ANON_KEY'];
final _corto = Platform.environment['CAMPUS_SB_JWT_CORTO'] != null;
const _db = 'supabase_db_campus_upiit';

String _sql(String q) {
  final r = Process.runSync('docker', ['exec', _db, 'psql', '-U', 'postgres', '-d', 'postgres',
      '-X', '-q', '-tA', '-v', 'ON_ERROR_STOP=1', '-c', q]);
  if (r.exitCode != 0) throw StateError('psql: ${r.stderr}');
  return (r.stdout as String).trim();
}

SupabaseClient _cliente() => SupabaseClient(_api!, _anon!,
    authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit));

SupabaseVisitRepository _repo(SupabaseClient c, String? Function() usuario) => SupabaseVisitRepository(
      client: c,
      currentUserId: usuario,
      findPlace: (_) => null,
      timeout: const Duration(seconds: 5),
    );

/// Espera a que el token caduque DE VERDAD: `exp` más los 30 s de tolerancia de
/// reloj de PostgREST. Si el repositorio fijara el token sin renovar, se rechazaría.
Future<void> _esperarCaducidad(SupabaseClient c) async {
  final caduca = DateTime.fromMillisecondsSinceEpoch(c.auth.currentSession!.expiresAt! * 1000);
  final espera = caduca.difference(DateTime.now()) + const Duration(seconds: 33);
  if (!espera.isNegative) await Future<void>.delayed(espera);
}

void main() {
  final omitir = _api == null || _anon == null || !_corto
      ? 'Requiere Supabase local con jwt_expiry corto (tests/sql/supabase_local.sh renovacion)'
      : null;
  final sufijo = Random().nextInt(1 << 32).toRadixString(16);
  final clave = 'Prueba-$sufijo-Renov!';
  String correo(String q) => 'renov-$q-$sufijo@campus.test';
  final lugar = '22222222-${sufijo.padLeft(8, '0').substring(0, 4)}-4000-8000-000000000001';
  late String idA, idB;
  int visitas(String id) => int.parse(_sql("select count(*) from public.visits where user_id = '$id'"));

  setUpAll(() async {
    if (omitir != null) return;
    expect(['127.0.0.1', 'localhost'], contains(Uri.parse(_api!).host));
    _sql("insert into public.places (id, name, description, category, qr_code) values "
        "('$lugar', 'Renovación', '', 'laboratorio', 'renov-$sufijo')");
    for (final q in ['a', 'b']) {
      final c = _cliente();
      final id = (await c.auth.signUp(email: correo(q), password: clave)).user!.id;
      q == 'a' ? idA = id : idB = id;
      await c.dispose();
    }
  });

  tearDownAll(() {
    if (omitir != null) return;
    _sql("delete from auth.users where email like 'renov-%-$sufijo@campus.test'; "
        "delete from public.places where id = '$lugar'");
  });

  test('token caducado: se renueva una vez y register_visit se envía una sola vez con el nuevo', () async {
    final c = _cliente();
    await c.auth.signInWithPassword(email: correo('a'), password: clave);
    final viejo = c.auth.currentSession!.accessToken;
    final repo = _repo(c, () => c.auth.currentUser?.id);
    await _esperarCaducidad(c);

    // El token viejo ya no sirve: prueba de que la caducidad es real.
    final directo = await HttpClient().postUrl(Uri.parse('$_api/rest/v1/rpc/register_visit')).then((r) {
      r.headers
        ..set('apikey', _anon!)
        ..set('Authorization', 'Bearer $viejo')
        ..contentType = ContentType.json;
      r.write('{"p_place_id": "$lugar", "p_method": "qr"}');
      return r.close();
    });
    expect(directo.statusCode, 401);
    await directo.drain<void>();

    final r = await repo.registerVisit(placeId: lugar, method: VisitMethod.qr);
    expect(r, isA<VisitRegistered>(), reason: '$r');
    expect(c.auth.currentSession!.accessToken, isNot(viejo));
    expect(c.auth.currentSession!.user.id, idA);
    expect(visitas(idA), 1, reason: 'una sola visita: sin reintentos');

    // El historial también renueva cuando vuelve a caducar.
    await _esperarCaducidad(c);
    final h = await repo.fetchHistory(limit: 10);
    expect(h.visits.single.id, (r as VisitRegistered).visit.id);
    await c.dispose();
  }, skip: omitir, timeout: const Timeout(Duration(minutes: 5)));

  test('nunca usa credenciales de otro usuario', () async {
    final c = _cliente();
    await c.auth.signInWithPassword(email: correo('b'), password: clave);
    final antesA = visitas(idA), antesB = visitas(idB);
    final r = await _repo(c, () => idA).registerVisit(placeId: lugar, method: VisitMethod.map);
    expect((r as VisitRegistrationFailed).failure.reason, VisitFailureReason.notAuthenticated);
    expect(visitas(idA), antesA);
    expect(visitas(idB), antesB);
    await c.dispose();
  }, skip: omitir);

  test('renovación revocada: sesión no válida, sin registro ni reintento', () async {
    final c = _cliente();
    await c.auth.signInWithPassword(email: correo('b'), password: clave);
    final repo = _repo(c, () => idB);
    // Cierre de sesión global desde otro dispositivo: revoca el refresh token.
    final otro = _cliente();
    await otro.auth.signInWithPassword(email: correo('b'), password: clave);
    await otro.auth.signOut(scope: SignOutScope.global);
    await otro.dispose();
    await _esperarCaducidad(c);
    final antes = visitas(idB);
    final r = await repo.registerVisit(placeId: lugar, method: VisitMethod.ar);
    expect((r as VisitRegistrationFailed).failure.reason, VisitFailureReason.notAuthenticated);
    expect(visitas(idB), antes);
    await c.dispose();
  }, skip: omitir, timeout: const Timeout(Duration(minutes: 5)));
}
