import 'package:campus_upiit_mobile/features/visits/models/visit.dart';
import 'package:campus_upiit_mobile/features/visits/models/visit_registration.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _fila({Object? method = 'qr', Object? places}) =>
    <String, dynamic>{
      'id': '7f1c2c1e-0000-4000-8000-000000000001',
      'user_id': '00000000-0000-4000-8000-000000000001',
      'place_id': 'p1',
      'method': method,
      'visited_at': '2026-12-07T09:00:00-06:00',
      'places': places,
    };

Map<String, dynamic> _lugar({bool active = true}) => <String, dynamic>{
  'id': 'p1',
  'name': 'Laboratorio de Redes',
  'description': '',
  'category': 'laboratorio',
  'qr_code': 'lab-redes',
  'active': active,
  'created_at': '2026-12-01T00:00:00Z',
};

void main() {
  group('VisitMethod', () {
    test('convierte los tres valores del check de public.visits', () {
      for (final m in VisitMethod.values) {
        expect(VisitMethod.parse(m.value), m);
      }
      expect(VisitMethod.values.map((m) => m.value), <String>['qr', 'map', 'ar']);
    });

    test('rechaza métodos no permitidos', () {
      for (final raw in <Object?>['QR', ' qr', 'nfc', '', null, 1]) {
        expect(VisitMethod.tryParse(raw), isNull, reason: '$raw');
        expect(() => VisitMethod.parse(raw), throwsFormatException);
      }
    });
  });

  group('Visit.fromMap', () {
    test('convierte una fila con la instalación unida', () {
      final v = Visit.fromMap(_fila(places: _lugar()));
      expect(v.id, '7f1c2c1e-0000-4000-8000-000000000001');
      expect(v.userId, '00000000-0000-4000-8000-000000000001');
      expect(v.placeId, 'p1');
      expect(v.method, VisitMethod.qr);
      expect(v.isDemo, isFalse);
      expect(v.isPlaceAvailable, isTrue);
      expect(v.placeName, 'Laboratorio de Redes');
    });

    test('lugar oculto o inactivo: se conserva la visita como no disponible', () {
      for (final places in <Object?>[null, _lugar(active: false)]) {
        final v = Visit.fromMap(_fila(places: places));
        expect(v.isPlaceAvailable, isFalse);
        expect(v.placeName, 'Instalación no disponible');
      }
    });

    test('sin place_id lo toma de la instalación unida (consulta de §9.10)', () {
      final fila = _fila(places: _lugar())..remove('place_id');
      expect(Visit.fromMap(fila).placeId, 'p1');
    });

    test('filas incompletas o con método inválido lanzan FormatException', () {
      expect(() => Visit.fromMap(_fila(method: 'nfc')), throwsFormatException);
      expect(() => Visit.fromMap(_fila()..remove('id')), throwsFormatException);
      expect(
        () => Visit.fromMap(_fila()..['visited_at'] = 'ayer'),
        throwsFormatException,
      );
    });
  });

  group('fechas', () {
    test('visited_at con zona se normaliza a UTC sin cambiar el instante', () {
      final v = Visit.fromMap(_fila());
      expect(v.visitedAt.isUtc, isTrue);
      expect(v.visitedAt, DateTime.utc(2026, 12, 7, 15));
      expect(v.visitedAtLocal.isUtc, isFalse);
      expect(v.visitedAtLocal.isAtSameMomentAs(v.visitedAt), isTrue);
    });

    test('el constructor acepta fechas locales y las guarda en UTC', () {
      final local = DateTime(2026, 12, 7, 9, 30);
      final v = Visit(
        id: 'x',
        placeId: 'p1',
        method: VisitMethod.map,
        visitedAt: local,
      );
      expect(v.visitedAt.isUtc, isTrue);
      expect(v.visitedAt.isAtSameMomentAs(local), isTrue);
    });
  });

  group('VisitRegistration', () {
    final visita = Visit(
      id: 'x',
      placeId: 'p1',
      method: VisitMethod.qr,
      visitedAt: DateTime.utc(2026),
    );

    String describir(VisitRegistration r) => switch (r) {
      VisitRegistered() => 'creada',
      VisitDuplicate() => 'duplicada',
      VisitRegistrationFailed(:final failure) => 'error ${failure.reason.name}',
    };

    test('distingue creado, duplicado y error', () {
      expect(describir(VisitRegistered(visita)), 'creada');
      expect(describir(VisitDuplicate(visita)), 'duplicada');
      const fallo = VisitRegistrationFailed(
        VisitFailure(VisitFailureReason.placeUnavailable),
      );
      expect(describir(fallo), 'error placeUnavailable');
      expect(fallo, isNot(isA<VisitRegistered>()));
    });

    test('cada motivo de error tiene un mensaje legible', () {
      for (final r in VisitFailureReason.values) {
        expect(VisitFailure(r).userMessage, isNotEmpty);
      }
      expect(
        const VisitFailure(VisitFailureReason.unknown, 'Sin red').userMessage,
        'Sin red',
      );
    });
  });
}
