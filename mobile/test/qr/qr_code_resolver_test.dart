import 'package:campus_upiit_mobile/features/catalog/data/local_seed_places.dart';
import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/qr/data/qr_code_resolver.dart';
import 'package:campus_upiit_mobile/features/qr/state/qr_scan_gate.dart';
import 'package:flutter_test/flutter_test.dart';

import '../map/map_test_helpers.dart';

/// Los 21 qr_code oficiales (supabase/seed.sql y catálogo local de Sprint 2).
const List<String> oficiales = <String>[
  'estacionamiento',
  'entrada-principal',
  'patio-principal',
  'entrada-edificio',
  'lobby',
  'lab-electronica',
  'lab-fisica',
  'lab-quimica',
  'lab-biologia',
  'banos-pb',
  'ventanillas',
  'lab-computo-1',
  'lab-computo-2',
  'lab-computo-3',
  'sala-maestros',
  'banos-pa',
  'banos-patio-maniobras',
  'patio-maniobras',
  'pasillo',
  'salones',
  'salones-fondo',
];

QrRejectReason? motivo(String raw) => switch (validateQrContent(raw)) {
  QrInvalidCode(:final reason) => reason,
  QrValidCode() => null,
};

void main() {
  group('Validación del formato', () {
    test('acepta el formato oficial y recorta solo los extremos', () {
      expect(validateQrContent('lab-fisica'), isA<QrValidCode>());
      expect(
        (validateQrContent('  lab-fisica\n') as QrValidCode).code,
        'lab-fisica',
      );
      expect(validateQrContent('a'), isA<QrValidCode>());
      expect(validateQrContent('a' * 64), isA<QrValidCode>());
      expect(validateQrContent('lab-computo-1'), isA<QrValidCode>());
    });

    test('códigos vacíos', () {
      expect(motivo(''), QrRejectReason.empty);
      expect(motivo('   \n\t'), QrRejectReason.empty);
    });

    test('códigos demasiado largos', () {
      expect(motivo('a' * 65), QrRejectReason.tooLong);
      expect(motivo('lab-${'x' * 200}'), QrRejectReason.tooLong);
    });

    test('URLs externas y acciones ajenas a la aplicación', () {
      for (final raw in <String>[
        'https://ejemplo.com/lab-fisica',
        'http://lab-fisica',
        'https://campus-upiit-ar.vercel.app/?qr=lab-fisica', // WebAR: etapa posterior
        'HTTPS://EJEMPLO.COM',
        'www.ejemplo.com',
        'javascript:alert(1)',
        'intent://scan/#Intent;scheme=zxing;end',
        'tel:5555555555',
        'sms:5555555555',
        'mailto:alguien@ejemplo.com',
        'geo:19.4,-99.1',
        'WIFI:S:red;T:WPA;P:clave;;',
        'file:///etc/passwd',
        'data:text/html,<script>alert(1)</script>',
        'mx.ipn.upiit.campus://login-callback',
        'lab-fisica://abrir',
      ]) {
        expect(motivo(raw), QrRejectReason.externalLink, reason: raw);
      }
    });

    test('contenido malformado', () {
      for (final raw in <String>[
        'LAB-FISICA',
        'Lab-fisica',
        'lab fisica',
        'lab_fisica',
        'lab-física',
        'lab.fisica',
        'lab/fisica',
        'lab-fisica\nlobby',
        '<script>alert(1)</script>',
        "lab-fisica' OR 1=1",
        '../lobby',
        '{"qr_code":"lobby"}',
        'lab-fisica?x=1',
      ]) {
        expect(motivo(raw), QrRejectReason.malformed, reason: raw);
      }
    });
  });

  group('Resolución con el PlacesController compartido', () {
    late PlacesController demo;

    setUp(() async {
      demo = PlacesController(localSeed: buildLocalSeedPlaces);
      await demo.refresh();
    });

    test('los 21 qr_code oficiales resuelven a su lugar (mismos objetos del catálogo)', () {
      expect(demo.places.map((p) => p.qrCode).toSet(), oficiales.toSet());
      for (final code in oficiales) {
        final r = resolveQrContent(code, demo);
        expect(r, isA<QrResolved>(), reason: code);
        final place = (r as QrResolved).place;
        expect(place.qrCode, code);
        expect(identical(place, demo.findByQrCode(code)), isTrue);
        expect(place.id, startsWith('local-place-'));
      }
    });

    test('identificadores con formato válido pero inexistentes', () {
      for (final code in <String>[
        'lab-fisica-2',
        'aula-999',
        'a' * 64,
        'biblioteca',
      ]) {
        final r = resolveQrContent(code, demo);
        expect(r, isA<QrRejected>(), reason: code);
        expect((r as QrRejected).reason, QrRejectReason.notFound);
        expect(r.code, code);
      }
    });

    test('los rechazos de formato no consultan el catálogo', () {
      final r = resolveQrContent('https://lab-fisica', demo);
      expect((r as QrRejected).reason, QrRejectReason.externalLink);
      expect(r.code, isNull);
    });

    test('instalaciones inactivas', () {
      final places = FakePlacesController(
        places: <Place>[
          testPlace('lab-fisica'),
          testPlace('cerrado', active: false),
        ],
      );
      final r = resolveQrContent('cerrado', places);
      expect((r as QrRejected).reason, QrRejectReason.inactive);
      expect(resolveQrContent('lab-fisica', places), isA<QrResolved>());
    });

    test('catálogo cargando o con error sin datos: no se resuelve; con datos previos sí', () {
      final cargando = FakePlacesController(loaded: false, loading: true);
      expect(resolveQrContent('lobby', cargando), isA<QrCatalogUnavailable>());
      expect(
        (resolveQrContent('lobby', cargando) as QrCatalogUnavailable).loading,
        isTrue,
      );

      final error = FakePlacesController(error: 'sin red');
      final r = resolveQrContent('lobby', error) as QrCatalogUnavailable;
      expect(r.loading, isFalse);
      expect(r.error, 'sin red');

      final desactualizado = FakePlacesController(
        places: <Place>[testPlace('lobby')],
        error: 'sin red',
      );
      expect(resolveQrContent('lobby', desactualizado), isA<QrResolved>());
    });
  });

  group('Bloqueo de lecturas repetidas', () {
    test('una lectura a la vez; el mismo código se bloquea mientras siga a la vista', () {
      var ahora = DateTime(2026, 12, 7, 12);
      final gate = QrScanGate(clock: () => ahora);
      expect(gate.tryAcquire('lobby'), isTrue);
      expect(gate.isBusy, isTrue);
      expect(gate.tryAcquire('lobby'), isFalse);
      expect(
        gate.tryAcquire('lab-fisica'),
        isFalse,
        reason: 'ocupado: ficha abierta',
      );
      gate.release();
      expect(
        gate.tryAcquire('lobby'),
        isFalse,
        reason: 'mismo código recién procesado',
      );
      // Sigue delante de la cámara: cada lectura renueva la espera.
      for (var i = 0; i < 5; i++) {
        ahora = ahora.add(const Duration(seconds: 2));
        expect(gate.tryAcquire('lobby'), isFalse, reason: 'aún a la vista ()');
      }
      // Lleva 3 s sin verse: se acepta otra vez.
      ahora = ahora.add(const Duration(seconds: 3));
      expect(gate.tryAcquire('lobby'), isTrue);
      gate.release();
      expect(
        gate.tryAcquire('lab-fisica'),
        isTrue,
        reason: 'otro código se acepta de inmediato',
      );
      gate.release();
      // Entrada manual: sin espera y sin olvidar el código de la cámara.
      expect(gate.tryAcquireManual(), isTrue);
      expect(gate.tryAcquireManual(), isFalse, reason: 'una a la vez');
      gate.release();
      expect(
        gate.tryAcquire('lab-fisica'),
        isFalse,
        reason: 'la cámara lo sigue viendo',
      );
      gate.reset();
      expect(gate.isBusy, isFalse);
      expect(gate.tryAcquire('lab-fisica'), isTrue);
    });
  });
}
