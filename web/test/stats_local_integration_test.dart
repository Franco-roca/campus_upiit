// Integración REAL de StatsController con admin_visit_stats en Supabase LOCAL
// (tests/sql/supabase_local.sh flutter). Se omite sin CAMPUS_SB_API_URL /
// CAMPUS_SB_ANON_KEY. Usuarios, lugares y visitas ficticios, borrados al final.
import 'dart:io';
import 'dart:math';

import 'package:campus_upiit_web/features/stats/services/stats_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _api = Platform.environment['CAMPUS_SB_API_URL'];
final _anon = Platform.environment['CAMPUS_SB_ANON_KEY'];
const _db = 'supabase_db_campus_upiit';

String _sql(String q) {
  final r = Process.runSync('docker', ['exec', _db, 'psql', '-U', 'postgres', '-d', 'postgres',
      '-X', '-q', '-tA', '-v', 'ON_ERROR_STOP=1', '-c', q]);
  if (r.exitCode != 0) throw StateError('psql: ${r.stderr}');
  return (r.stdout as String).trim();
}

SupabaseClient _cliente() => SupabaseClient(_api!, _anon!,
    authOptions: const AuthClientOptions(autoRefreshToken: false, authFlowType: AuthFlowType.implicit));

StatsController _panel(SupabaseClient c) => StatsController(
      query: (f, t) => c.rpc('admin_visit_stats', params: {'p_from': f, 'p_to': t}),
    );

void main() {
  final omitir = _api == null || _anon == null
      ? 'Requiere Supabase local (tests/sql/supabase_local.sh flutter)'
      : null;
  final sufijo = Random().nextInt(1 << 32).toRadixString(16);
  final admin = 'web-stats-admin-$sufijo@campus.test';
  final visitante = 'web-stats-v-$sufijo@campus.test';
  final clave = 'Prueba-$sufijo-${Random().nextInt(1 << 30)}';
  final lugares = [for (var i = 1; i <= 3; i++) 'b0000000-0000-4000-8000-${sufijo.padLeft(8, '0')}000$i'];

  setUpAll(() async {
    if (omitir != null) return;
    for (final correo in [admin, visitante]) {
      final c = _cliente();
      await c.auth.signUp(email: correo, password: clave);
      await c.dispose();
    }
    _sql("update public.profiles set role = 'admin' where id = (select id from auth.users where email = '$admin')");
    _sql("insert into public.places (id, name, description, category, qr_code, zone, active) values "
        "('${lugares[0]}', 'Web stats 1', '', 'laboratorio', 'web-s1-$sufijo', 'exterior', true), "
        "('${lugares[1]}', 'Web stats 2', '', 'laboratorio', 'web-s2-$sufijo', null, true), "
        "('${lugares[2]}', 'Web stats 3', '', 'laboratorio', 'web-s3-$sufijo', 'patio_maniobras', true)");
    // 2,300 visitas del 1 al 23 de mayo de 2033 (hora de México); P2 queda inactivo.
    _sql("insert into public.visits (user_id, place_id, method, visited_at) "
        "select (select id from auth.users where email = case when g % 3 = 0 then '$admin' else '$visitante' end), "
        "(array['${lugares[0]}', '${lugares[1]}']::uuid[])[g % 2 + 1], (array['qr', 'map', 'ar'])[g % 3 + 1], "
        "('2033-05-01'::date + g / 100)::timestamp at time zone 'America/Mexico_City' + (g % 100) * interval '13 minutes' "
        "from generate_series(0, 2299) g");
    _sql("update public.places set active = false where id = '${lugares[1]}'");
  });

  tearDownAll(() {
    if (omitir != null) return;
    _sql("delete from auth.users where email in ('$admin', '$visitante')");
    _sql("delete from public.places where id in ('${lugares.join("', '")}')");
  });

  test('administrador real: mayo de 2033 sin truncar y cuadrado con SQL independiente', () async {
    final c = _cliente();
    await c.auth.signInWithPassword(email: admin, password: clave);
    final panel = _panel(c);
    await panel.selectRange(DateTime(2033, 5, 1), DateTime(2033, 5, 31));
    expect(panel.errorMessage, isNull);
    final s = panel.stats!;
    const rango = "visited_at >= '2033-05-01'::timestamp at time zone 'America/Mexico_City' "
        "and visited_at < '2033-06-01'::timestamp at time zone 'America/Mexico_City'";
    expect(s.totalVisits, int.parse(_sql('select count(*) from public.visits where $rango')));
    expect(s.totalVisits, 2300);
    expect(s.uniqueVisitors, int.parse(_sql('select count(distinct user_id) from public.visits where $rango')));
    for (final m in ['qr', 'map', 'ar']) {
      expect(s.byMethod[m], int.parse(_sql("select count(*) from public.visits where $rango and method = '$m'")));
    }
    expect(s.byDay, hasLength(31));
    expect(s.byDay.skip(23).every((d) => d.visits == 0), isTrue);
    final inactivo = s.byPlace.singleWhere((p) => p.placeId == lugares[1]);
    expect(inactivo.active, isFalse);
    expect(inactivo.count, int.parse(_sql("select count(*) from public.visits where $rango and place_id = '${lugares[1]}'")));
    expect(s.unvisitedActivePlaces.map((p) => p.placeId), contains(lugares[2]));
    expect(s.unvisitedActivePlaces.map((p) => p.placeId), isNot(contains(lugares[1])));

    // Cierre de sesión con una consulta en curso: la respuesta se descarta.
    final pendiente = panel.selectPreset(7);
    panel.clear();
    await pendiente;
    expect(panel.stats, isNull);
    await c.auth.signOut();
    panel.dispose();
    await c.dispose();
  }, skip: omitir);

  test('visitante real: permisos insuficientes y ninguna cifra', () async {
    final c = _cliente();
    await c.auth.signInWithPassword(email: visitante, password: clave);
    final panel = _panel(c);
    await panel.selectRange(DateTime(2033, 5, 1), DateTime(2033, 5, 31));
    expect(panel.stats, isNull);
    expect(panel.errorMessage, contains('Permisos insuficientes'));
    panel.dispose();
    await c.dispose();
  }, skip: omitir);
}
