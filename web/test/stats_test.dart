// StatsController y StatsPage con la RPC admin_visit_stats SIMULADA.
import 'dart:async';
import 'dart:io';

import 'package:campus_upiit_web/core/theme/app_theme.dart';
import 'package:campus_upiit_web/features/stats/pages/stats_page.dart';
import 'package:campus_upiit_web/features/stats/services/stats_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 2026-12-08 03:00 UTC = 2026-12-07 21:00 en Ciudad de México.
DateTime _ahora() => DateTime.utc(2026, 12, 8, 3);

/// Respuesta coherente de admin_visit_stats para [from, to).
Map<String, Object?> respuesta(String from, String to, {int total = 2600, Map<String, int>? metodos}) {
  final inicio = DateTime.parse('${from}T00:00:00Z');
  final dias = DateTime.parse('${to}T00:00:00Z').difference(inicio).inDays;
  // Reparto válido para cualquier total: el lugar inactivo recibe una parte.
  final inactivas = total ~/ 26;
  final m = metodos ?? <String, int>{'qr': total - 2 * (total ~/ 13), 'map': total ~/ 13, 'ar': total ~/ 13};
  return <String, Object?>{
    'from': from,
    'to': to,
    'timezone': 'America/Mexico_City',
    'total_visits': total,
    'unique_visitors': total == 0 ? 0 : 40,
    'by_method': m,
    'by_zone': total == 0
        ? <Object>[]
        : <Object>[
            {'zone': 'exterior', 'visits': total - inactivas},
            {'zone': null, 'visits': inactivas},
          ],
    'by_place': total == 0
        ? <Object>[]
        : <Object>[
            {'place_id': 'p1', 'name': 'Biblioteca', 'zone': 'exterior', 'active': true, 'visits': total - inactivas},
            {'place_id': 'p2', 'name': 'Taller viejo', 'zone': null, 'active': false, 'visits': inactivas},
          ],
    'top_places': total == 0
        ? <Object>[]
        : <Object>[
            {'place_id': 'p1', 'name': 'Biblioteca', 'zone': 'exterior', 'active': true, 'visits': total - inactivas},
            {'place_id': 'p2', 'name': 'Taller viejo', 'zone': null, 'active': false, 'visits': inactivas},
          ],
    'by_day': <Object>[
      for (var i = 0; i < dias; i++)
        {
          'date': StatsPeriod.iso(inicio.add(Duration(days: i))),
          'visits': i == 0 ? total : 0,
        },
    ],
    'unvisited_active_places': <Object>[
      {'place_id': 'p3', 'name': 'Auditorio', 'zone': 'edificio_principal'},
    ],
    'inactive_place_visits': inactivas,
  };
}

/// Consulta simulada que registra cada llamada y responde a demanda.
class _Rpc {
  final llamadas = <(String, String)>[];
  final pendientes = <Completer<Object?>>[];
  Object? Function(String from, String to)? automatica;

  Future<Object?> call(String from, String to) {
    llamadas.add((from, to));
    if (automatica != null) {
      try {
        return Future<Object?>.value(automatica!(from, to));
      } catch (e) {
        return Future<Object?>.error(e);
      }
    }
    final c = Completer<Object?>();
    pendientes.add(c);
    return c.future;
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  group('StatsController', () {
    test('periodo por defecto: 30 días hasta hoy en hora de México, con [from, to)', () async {
      final rpc = _Rpc()..automatica = respuesta;
      final c = StatsController(query: rpc.call, now: _ahora);
      await c.refresh();
      expect(rpc.llamadas.single, ('2026-11-08', '2026-12-08'));
      expect(c.period.days, 30);
      expect(c.stats!.totalVisits, 2600);
    });

    test('contrato: más de 2,000 visitas, métodos, zona nula, lugar inactivo y días', () async {
      final rpc = _Rpc()..automatica = respuesta;
      final c = StatsController(query: rpc.call, now: _ahora);
      await c.selectPreset(7);
      expect(rpc.llamadas.single, ('2026-12-01', '2026-12-08'));
      final s = c.stats!;
      expect(s.totalVisits, 2600);
      expect(s.uniqueVisitors, 40);
      expect(s.byMethod, {'qr': 2200, 'map': 200, 'ar': 200});
      expect(s.byZone.last.zone, isNull);
      expect(s.byPlace.last.active, isFalse);
      expect(s.inactivePlaceVisits, 100);
      expect(s.byDay, hasLength(7));
      expect(s.unvisitedActivePlaces.single.name, 'Auditorio');
    });

    test('un método desconocido se conserva con su nombre y nunca se suma a qr', () async {
      final rpc = _Rpc()
        ..automatica = (f, t) => respuesta(f, t, total: 10, metodos: {'qr': 5, 'map': 2, 'ar': 1, 'nfc': 2});
      final c = StatsController(query: rpc.call, now: _ahora);
      await c.selectPreset(7);
      expect(c.stats!.byMethod['qr'], 5);
      expect(c.stats!.unknownMethods, {'nfc': 2});
    });

    testWidgets('métodos en orden fijo y el desconocido con su nombre', (tester) async {
      final rpc = _Rpc()
        ..automatica = (f, t) => respuesta(f, t, total: 10, metodos: {'ar': 1, 'nfc': 2, 'map': 2, 'qr': 5});
      final c = StatsController(query: rpc.call, now: _ahora);
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: Scaffold(body: StatsPage(statsController: c))));
      await c.refresh();
      await tester.pumpAndSettle();
      final etiquetas = ['Por código QR', 'Desde el mapa', 'Desde AR', 'Método «nfc»'];
      // Orden de lectura: fila y luego columna (el Wrap puede partir en filas).
      final xs = [for (final e in etiquetas) tester.getTopLeft(find.text(e)).dy * 10000 + tester.getTopLeft(find.text(e)).dx];
      expect(xs, orderedEquals([...xs]..sort()));
    });

    test('respuestas inválidas: error de formato y ninguna cifra', () async {
      final invalidas = <Object? Function(String, String)>[
        (f, t) => 'texto',
        (f, t) => respuesta('2026-01-01', t),
        (f, t) => respuesta(f, t)..['total_visits'] = -1,
        (f, t) => respuesta(f, t)..['total_visits'] = '2600',
        (f, t) => respuesta(f, t)..['total_visits'] = 2601,
        (f, t) => respuesta(f, t)..['by_method'] = {'qr': 2000, 'map': 600},
        (f, t) => respuesta(f, t)..['by_day'] = (respuesta(f, t)['by_day']! as List).sublist(1),
        (f, t) => respuesta(f, t)..['by_place'] = [{'place_id': 'p1', 'name': 'X', 'zone': null, 'active': 'sí', 'visits': 2600}],
        (f, t) => respuesta(f, t)..remove('unvisited_active_places'),
      ];
      for (final r in invalidas) {
        final c = StatsController(query: (_Rpc()..automatica = r).call, now: _ahora);
        await c.refresh();
        expect(c.stats, isNull);
        expect(c.errorMessage, contains('formato inesperado'));
      }
    });

    test('errores: permisos, sesión, periodo, servidor y conexión sin presentar ceros', () async {
      final casos = <(Object, String)>[
        (const PostgrestException(message: 'denegado SQL', code: '42501'), 'Permisos insuficientes'),
        (const PostgrestException(message: 'x', code: '28000'), 'sesión expiró'),
        (const PostgrestException(message: 'x', code: 'PGRST303'), 'sesión expiró'),
        (const PostgrestException(message: 'x', code: '54000'), 'Periodo no válido'),
        (const PostgrestException(message: 'x', code: '200'), 'formato inesperado'),
        (const PostgrestException(message: 'x', code: 'XX000'), 'No se pudieron consultar'),
        (const SocketException('sin red'), 'Error de conexión'),
        (TimeoutException('lento'), 'Error de conexión'),
      ];
      for (final (error, mensaje) in casos) {
        final c = StatsController(query: (_Rpc()..automatica = (f, t) => throw error).call, now: _ahora);
        await c.refresh();
        expect(c.stats, isNull, reason: '$error');
        expect(c.errorMessage, contains(mensaje), reason: '$error');
        expect(c.errorMessage, isNot(contains('SQL')));
      }
    });

    test('reintento tras un error de conexión', () async {
      var fallar = true;
      final rpc = _Rpc()..automatica = (f, t) => fallar ? throw const SocketException('x') : respuesta(f, t);
      final c = StatsController(query: rpc.call, now: _ahora);
      await c.refresh();
      expect(c.errorMessage, isNotNull);
      fallar = false;
      await c.refresh();
      expect(c.errorMessage, isNull);
      expect(c.stats!.totalVisits, 2600);
    });

    test('respuestas fuera de orden: gana el último periodo elegido', () async {
      final rpc = _Rpc();
      final c = StatsController(query: rpc.call, now: _ahora);
      final a = c.selectPreset(7);
      final b = c.selectPreset(90);
      rpc.pendientes[1].complete(respuesta(rpc.llamadas[1].$1, rpc.llamadas[1].$2, total: 9));
      await b;
      rpc.pendientes[0].complete(respuesta(rpc.llamadas[0].$1, rpc.llamadas[0].$2, total: 7));
      await a;
      expect(c.period.presetDays, 90);
      expect(c.stats!.totalVisits, 9);
      expect(c.stats!.byDay, hasLength(90));
    });

    test('cerrar sesión descarta la respuesta pendiente', () async {
      final rpc = _Rpc();
      final c = StatsController(query: rpc.call, now: _ahora);
      final pendiente = c.refresh();
      expect(c.isLoading, isTrue);
      c.clear();
      rpc.pendientes.single.complete(respuesta(rpc.llamadas.single.$1, rpc.llamadas.single.$2));
      await pendiente;
      expect(c.stats, isNull);
      expect(c.isLoading, isFalse);
      expect(c.errorMessage, isNull);
    });

    test('rango personalizado inclusivo; más de 366 días se rechaza sin consultar', () async {
      final rpc = _Rpc()..automatica = respuesta;
      final c = StatsController(query: rpc.call, now: _ahora);
      await c.selectRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30));
      expect(rpc.llamadas.single, ('2026-11-01', '2026-12-01'));
      expect(c.period.presetDays, isNull);
      await c.selectRange(DateTime(2025, 1, 1), DateTime(2026, 1, 2));
      expect(rpc.llamadas, hasLength(1));
      expect(c.errorMessage, contains('366'));
      expect(c.stats, isNull);
    });

    test('modo demostración: no consulta ni simula cifras', () async {
      final c = StatsController(now: _ahora);
      expect(c.isDemo, isTrue);
      await c.refresh();
      expect(c.stats, isNull);
      expect(c.errorMessage, isNull);
    });
  });

  group('StatsPage', () {
    Future<void> montar(WidgetTester tester, StatsController c) async {
      tester.view.physicalSize = const Size(1280, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: StatsPage(statsController: c))),
      ));
    }

    testWidgets('carga y luego indicadores, lugares, zonas, días y activas sin visitas', (tester) async {
      final rpc = _Rpc();
      final c = StatsController(query: rpc.call, now: _ahora);
      await montar(tester, c);
      unawaited(c.refresh());
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      rpc.pendientes.single.complete(respuesta(rpc.llamadas.single.$1, rpc.llamadas.single.$2));
      await tester.pumpAndSettle();
      expect(find.text('2600'), findsOneWidget);
      expect(find.text('Visitantes únicos'), findsOneWidget);
      expect(find.text('Taller viejo (inactiva)'), findsOneWidget);
      expect(find.text('Sin zona'), findsOneWidget);
      expect(find.text('A instalaciones hoy inactivas'), findsOneWidget);
      expect(find.text('Evolución diaria'), findsOneWidget);
      expect(find.text('Auditorio'), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-demo')), findsNothing);
    });

    testWidgets('cambiar a 7 días consulta ese periodo y lo muestra', (tester) async {
      final rpc = _Rpc()..automatica = respuesta;
      final c = StatsController(query: rpc.call, now: _ahora);
      await montar(tester, c);
      await c.refresh();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('stats-preset-7')));
      await tester.pumpAndSettle();
      expect(rpc.llamadas.last, ('2026-12-01', '2026-12-08'));
      expect((tester.widget(find.byKey(const ValueKey('stats-period'))) as Text).data, contains('7 días'));
    });

    testWidgets('periodo vacío y error con reintento', (tester) async {
      var fallar = true;
      final rpc = _Rpc()
        ..automatica = (f, t) => fallar ? throw const SocketException('x') : respuesta(f, t, total: 0, metodos: {'qr': 0, 'map': 0, 'ar': 0});
      final c = StatsController(query: rpc.call, now: _ahora);
      await montar(tester, c);
      await c.refresh();
      await tester.pumpAndSettle();
      expect(find.text('Error de conexión al consultar estadísticas.'), findsOneWidget);
      expect(find.text('0'), findsNothing, reason: 'un error no se muestra como cero visitas');
      fallar = false;
      await tester.tap(find.byKey(const ValueKey('stats-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('stats-empty')), findsOneWidget);
      expect(find.byKey(const ValueKey('stats-error')), findsNothing);
      expect(find.text('Auditorio'), findsOneWidget);
    });

    testWidgets('modo demostración identificado y sin cifras', (tester) async {
      final c = StatsController(now: _ahora);
      await montar(tester, c);
      await c.refresh();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('stats-demo')), findsOneWidget);
      expect(find.text('Visitas totales'), findsNothing);
    });
  });
}
