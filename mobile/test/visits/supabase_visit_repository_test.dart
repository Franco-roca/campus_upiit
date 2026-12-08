// SupabaseVisitRepository con el SupabaseClient real contra un PostgREST
// SIMULADO (servidor HTTP en 127.0.0.1). Sin red externa ni Supabase real.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/visits/data/supabase_visit_repository.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit_registration.dart';
import 'package:campus_upiit_mobile/features/visits/services/visits_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'visits_test_helpers.dart';

const _a = 'a0000000-0000-4000-8000-00000000000a';
const _b = 'b0000000-0000-4000-8000-00000000000b';
const _lugar = '10000000-0000-4000-8000-000000000001';

class _Peticion {
  _Peticion(this.metodo, this.uri, this.autorizacion, this.cuerpo);
  final String metodo;
  final Uri uri;
  final String? autorizacion;
  final Object? cuerpo;
}

/// Respuesta: (estado, cuerpo JSON o texto) o `null` para cortar la conexión.
typedef _Responder = FutureOr<(int, Object?)?> Function(_Peticion p);

class _Servidor {
  late final HttpServer _http;
  final peticiones = <_Peticion>[];
  _Responder responder = (_) => (200, <Object>[]);

  String get url => 'http://127.0.0.1:${_http.port}';

  static Future<_Servidor> iniciar() async {
    final s = _Servidor();
    s._http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    s._http.listen(s._atender);
    return s;
  }

  Future<void> _atender(HttpRequest r) async {
    final texto = await utf8.decoder.bind(r).join();
    final p = _Peticion(r.method, r.uri, r.headers.value('authorization'),
        texto.isEmpty ? null : jsonDecode(texto));
    peticiones.add(p);
    final respuesta = await responder(p);
    if (respuesta == null) {
      (await r.response.detachSocket()).destroy();
      return;
    }
    final (estado, cuerpo) = respuesta;
    r.response
      ..statusCode = estado
      ..headers.contentType = ContentType.json
      ..write(cuerpo is String ? cuerpo : jsonEncode(cuerpo));
    await r.response.close();
  }

  Future<void> cerrar() => _http.close(force: true);
}

String _jwt(String sub) {
  String parte(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  const exp = 4102444800; // 2100-01-01: determinista y sin caducar
  return '${parte({'alg': 'HS256', 'typ': 'JWT'})}.${parte({'sub': sub, 'exp': exp, 'role': 'authenticated'})}.firma';
}

Future<void> _sesion(SupabaseClient client, String userId) => client.auth.recoverSession(jsonEncode({
  'access_token': _jwt(userId),
  'token_type': 'bearer',
  'expires_in': 3600,
  'refresh_token': 'r-$userId',
  'user': {
    'id': userId,
    'aud': 'authenticated',
    'role': 'authenticated',
    'email': '$userId@campus.test',
    'app_metadata': <String, Object>{},
    'user_metadata': <String, Object>{},
    'created_at': '2026-12-01T00:00:00Z',
  },
}));

Map<String, Object?> _fila(String id, String visitedAt, {String user = _a, String place = _lugar}) =>
    {'id': id, 'user_id': user, 'place_id': place, 'method': 'qr', 'visited_at': visitedAt};

Map<String, Object?> _error(String code) =>
    {'code': code, 'message': 'mensaje SQL interno $code', 'details': null, 'hint': null};

void main() {
  late _Servidor servidor;
  late SupabaseClient client;
  late SupabaseVisitRepository repo;
  String? usuario = _a;
  final catalogo = <String, Place>{_lugar: lugar(_lugar)};

  SupabaseVisitRepository nuevoRepo(SupabaseClient c) => SupabaseVisitRepository(
        client: c,
        currentUserId: () => usuario,
        findPlace: (id) => catalogo[id],
        timeout: const Duration(seconds: 3),
      );

  setUp(() async {
    usuario = _a;
    servidor = await _Servidor.iniciar();
    client = SupabaseClient(servidor.url, 'clave-local-ficticia',
        authOptions: const AuthClientOptions(autoRefreshToken: false));
    await _sesion(client, _a);
    repo = nuevoRepo(client);
  });

  tearDown(() async {
    await client.dispose();
    await servidor.cerrar();
  });

  Future<VisitFailureReason?> motivo(Future<VisitRegistration> r) async =>
      switch (await r) { VisitRegistrationFailed(:final failure) => failure.reason, _ => null };

  group('registro', () {
    test('registered: parámetros RPC exactos, token de la sesión y fecha del servidor en UTC', () async {
      servidor.responder = (_) => (200, {
            'status': 'registered',
            'visit_id': 'v-1',
            'visited_at': '2026-12-07T21:15:30.123456+00:00',
          });
      final r = await repo.registerVisit(placeId: _lugar, method: VisitMethod.qr);

      final p = servidor.peticiones.single;
      expect(p.metodo, 'POST');
      expect(p.uri.path, '/rest/v1/rpc/register_visit');
      expect(p.cuerpo, {'p_place_id': _lugar, 'p_method': 'qr'});
      expect(p.autorizacion, 'Bearer ${_jwt(_a)}');
      final visita = (r as VisitRegistered).visit;
      expect(visita.id, 'v-1');
      expect(visita.isDemo, isFalse);
      expect(visita.userId, _a);
      expect(visita.placeName, 'Lugar $_lugar');
      expect(visita.visitedAt.isUtc, isTrue);
      expect(visita.visitedAt, DateTime.utc(2026, 12, 7, 21, 15, 30, 123, 456));
      expect(visita.visitedAtLocal, visita.visitedAt.toLocal());
    });

    test('duplicate devuelve la visita existente; un desfase horario se normaliza a UTC', () async {
      servidor.responder = (_) => (200, {
            'status': 'duplicate',
            'visit_id': 'v-0',
            'visited_at': '2026-12-07T23:15:00+02:00',
          });
      final r = await repo.registerVisit(placeId: _lugar, method: VisitMethod.qr);
      final visita = (r as VisitDuplicate).existing;
      expect(visita.id, 'v-0');
      expect(visita.visitedAt, DateTime.utc(2026, 12, 7, 21, 15));
    });

    test('códigos SQLSTATE y PGRST por el campo code, no por el estado HTTP', () async {
      const casos = <(int, String, VisitFailureReason)>[
        (401, '28000', VisitFailureReason.notAuthenticated),
        (403, '42501', VisitFailureReason.permissionDenied),
        (400, '22023', VisitFailureReason.invalidMethod),
        (500, 'P0002', VisitFailureReason.placeUnavailable),
        (500, '0A000', VisitFailureReason.unknown),
        (401, 'PGRST303', VisitFailureReason.notAuthenticated),
        (404, 'PGRST202', VisitFailureReason.unknown),
        (400, 'P0002', VisitFailureReason.placeUnavailable),
      ];
      for (final (estado, codigo, esperado) in casos) {
        servidor.responder = (_) => (estado, _error(codigo));
        final r = await repo.registerVisit(placeId: _lugar, method: VisitMethod.qr);
        final fallo = (r as VisitRegistrationFailed).failure;
        expect(fallo.reason, esperado, reason: codigo);
        expect(fallo.userMessage, isNot(contains('SQL')), reason: codigo);
      }
    });

    test('HTTP sin cuerpo de PostgREST: error interno, no de red', () async {
      servidor.responder = (_) => (502, '<html>Bad Gateway</html>');
      expect(await motivo(repo.registerVisit(placeId: _lugar, method: VisitMethod.qr)),
          VisitFailureReason.unknown);
    });

    test('conexión cortada: error de red y una sola petición (sin reintento automático)', () async {
      servidor.responder = (_) => null;
      expect(await motivo(repo.registerVisit(placeId: _lugar, method: VisitMethod.qr)),
          VisitFailureReason.network);
      expect(servidor.peticiones, hasLength(1));
    });

    test('servidor inalcanzable: error de red', () async {
      await servidor.cerrar();
      expect(await motivo(repo.registerVisit(placeId: _lugar, method: VisitMethod.qr)),
          VisitFailureReason.network);
    });

    test('respuestas JSON inválidas: incompletas, tipos incorrectos, estado desconocido o fecha sin zona', () async {
      final invalidas = <Object>[
        {'status': 'registered', 'visited_at': '2026-12-07T21:15:00Z'},
        {'status': 'registered', 'visit_id': 7, 'visited_at': '2026-12-07T21:15:00Z'},
        {'status': 'registered', 'visit_id': '', 'visited_at': '2026-12-07T21:15:00Z'},
        {'status': 'created', 'visit_id': 'v', 'visited_at': '2026-12-07T21:15:00Z'},
        {'visit_id': 'v', 'visited_at': '2026-12-07T21:15:00Z'},
        {'status': 'registered', 'visit_id': 'v', 'visited_at': '2026-12-07T21:15:00'},
        {'status': 'registered', 'visit_id': 'v', 'visited_at': 'ayer'},
        {'status': 'registered', 'visit_id': 'v', 'visited_at': 1765142100},
        <Object>[],
        'texto',
      ];
      for (final cuerpo in invalidas) {
        servidor.responder = (_) => (200, cuerpo);
        expect(await motivo(repo.registerVisit(placeId: _lugar, method: VisitMethod.qr)),
            VisitFailureReason.invalidResponse, reason: '$cuerpo');
      }
    });
  });

  group('historial', () {
    test('consulta propia, orden compuesto y límite + 1; la fila extra no se pierde', () async {
      final filas = [
        for (var i = 0; i < 51; i++)
          _fila('v-${(100 - i).toString().padLeft(3, '0')}',
              '2026-12-07T21:${(59 - i).toString().padLeft(2, '0')}:00.000${i.toString().padLeft(3, '0')}+00:00'),
      ];
      servidor.responder = (p) => (200, p.uri.queryParameters['or'] == null ? filas : filas.sublist(50));

      final primera = await repo.fetchHistory(limit: 50);
      final q = servidor.peticiones.single.uri.queryParameters;
      expect(servidor.peticiones.single.uri.path, '/rest/v1/visits');
      expect(q['user_id'], 'eq.$_a');
      expect(q['order'], 'visited_at.desc.nullslast,id.desc.nullslast');
      expect(q['limit'], '51');
      expect(q.containsKey('offset'), isFalse);
      expect(q['select']!.replaceAll(' ', ''), 'id,user_id,place_id,method,visited_at');
      expect(primera.visits, hasLength(50));
      expect(primera.hasMore, isTrue);

      final segunda = await repo.fetchHistory(limit: 50, after: primera.visits.last);
      final cursor = servidor.peticiones.last.uri.queryParameters['or'];
      // Cursor con la fecha exacta del servidor (microsegundos) y desempate por id.
      const sello = '"2026-12-07T21:10:00.000049+00:00"';
      expect(cursor, '(visited_at.lt.$sello,and(visited_at.eq.$sello,id.lt.v-051))');
      expect(segunda.visits.single.id, 'v-050');
      expect(segunda.hasMore, isFalse);
    });

    test('visitas con la misma fecha: el cursor desempata por id', () async {
      const misma = '2026-12-07T21:00:00.5+00:00';
      servidor.responder = (_) => (200, [_fila('v-3', misma), _fila('v-2', misma), _fila('v-1', misma)]);
      final r = await repo.fetchHistory(limit: 2);
      expect(r.visits.map((v) => v.id), ['v-3', 'v-2']);
      expect(r.hasMore, isTrue);
      await repo.fetchHistory(limit: 2, after: r.visits.last);
      expect(servidor.peticiones.last.uri.queryParameters['or'],
          '(visited_at.lt."$misma",and(visited_at.eq."$misma",id.lt.v-2))');
    });

    test('un administrador también consulta solo lo suyo; una fila ajena se rechaza', () async {
      servidor.responder = (_) => (200, [_fila('v-1', '2026-12-07T21:00:00Z'), _fila('v-x', '2026-12-07T20:00:00Z', user: _b)]);
      await expectLater(repo.fetchHistory(limit: 50),
          throwsA(isA<VisitFailure>().having((f) => f.reason, 'reason', VisitFailureReason.invalidResponse)));
      expect(servidor.peticiones.single.uri.queryParameters['user_id'], 'eq.$_a');
    });

    test('instalación inactiva o fuera del catálogo: se conserva la visita sin consultas extra', () async {
      servidor.responder = (_) => (200, [_fila('v-1', '2026-12-07T21:00:00Z', place: 'lugar-retirado')]);
      final r = await repo.fetchHistory(limit: 50);
      expect(r.visits.single.place, isNull);
      expect(r.visits.single.placeName, Visit.unavailablePlaceName);
      expect(servidor.peticiones, hasLength(1));
    });

    test('errores del historial con motivo estable', () async {
      servidor.responder = (_) => (401, _error('PGRST303'));
      await expectLater(repo.fetchHistory(),
          throwsA(isA<VisitFailure>().having((f) => f.reason, 'reason', VisitFailureReason.notAuthenticated)));
      servidor.responder = (_) => null;
      await expectLater(repo.fetchHistory(),
          throwsA(isA<VisitFailure>().having((f) => f.reason, 'reason', VisitFailureReason.network)));
      servidor.responder = (_) => (200, [{'id': 'v', 'user_id': _a, 'place_id': _lugar, 'method': 'nfc', 'visited_at': '2026-12-07T21:00:00Z'}]);
      await expectLater(repo.fetchHistory(),
          throwsA(isA<VisitFailure>().having((f) => f.reason, 'reason', VisitFailureReason.invalidResponse)));
    });
  });

  group('sesiones', () {
    test('sin usuario o con la sesión de otro usuario no se envía nada', () async {
      usuario = null;
      expect(await motivo(repo.registerVisit(placeId: _lugar, method: VisitMethod.qr)),
          VisitFailureReason.notAuthenticated);
      usuario = _b; // la app cree que es B, pero el cliente tiene la sesión de A
      expect(await motivo(repo.registerVisit(placeId: _lugar, method: VisitMethod.qr)),
          VisitFailureReason.notAuthenticated);
      await expectLater(repo.fetchHistory(), throwsA(isA<VisitFailure>()));
      expect(servidor.peticiones, isEmpty);
    });

    test('una operación iniciada con A viaja con el token de A aunque la sesión cambie a B', () async {
      final soltar = Completer<void>();
      servidor.responder = (_) async {
        await soltar.future;
        return (200, {'status': 'registered', 'visit_id': 'v-1', 'visited_at': '2026-12-07T21:00:00Z'});
      };
      final pendiente = repo.registerVisit(placeId: _lugar, method: VisitMethod.qr);
      await _sesion(client, _b); // cambio de sesión antes de que salga la petición
      usuario = _b;
      while (servidor.peticiones.isEmpty) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(servidor.peticiones.single.autorizacion, 'Bearer ${_jwt(_a)}');
      soltar.complete();
      await pendiente;
    });

    test('el controlador descarta la respuesta tardía de la sesión anterior', () async {
      final soltar = Completer<void>();
      servidor.responder = (p) async {
        if (p.uri.path.endsWith('register_visit')) {
          await soltar.future;
          return (200, {'status': 'registered', 'visit_id': 'v-1', 'visited_at': '2026-12-07T21:00:00Z'});
        }
        return (200, <Object>[]);
      };
      final visitas = VisitsController(repository: repo, pageSize: 50)..startSession(_a);
      addTearDown(visitas.dispose);
      final pendiente = visitas.register(_lugar, VisitMethod.qr);
      await visitas.endSession();
      usuario = _b;
      await _sesion(client, _b);
      visitas.startSession(_b);
      soltar.complete();
      expect(await pendiente, isNull);
      expect(visitas.lastRegistration, isNull);
      expect(visitas.history, isEmpty);
    });

    test('cerrar sesión no borra nada en el servidor', () async {
      final visitas = VisitsController(repository: repo)..startSession(_a);
      addTearDown(visitas.dispose);
      await visitas.endSession();
      await repo.clearLocalData();
      expect(servidor.peticiones, isEmpty);
    });
  });
}
