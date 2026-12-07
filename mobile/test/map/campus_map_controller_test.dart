import 'package:campus_upiit_mobile/features/map/data/campus_map_views.dart';
import 'package:campus_upiit_mobile/features/map/data/map_place.dart';
import 'package:campus_upiit_mobile/features/map/data/map_places_source.dart';
import 'package:campus_upiit_mobile/features/map/state/campus_map_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'map_test_helpers.dart';

void main() {
  test('modo demostración: 21 lugares, 7/6/3/5 y vista inicial general', () async {
    final c = CampusMapController(source: const DemoMapPlacesSource());
    expect(c.view.id, CampusMapViews.generalId);
    await c.load();
    expect(c.status, MapLoadStatus.ready);
    expect(c.isDemo, isTrue);
    expect(c.places.length, 21);
    expect(c.placesInView, isEmpty, reason: 'el mapa general no tiene lugares');
    final counts = <int>[];
    for (final id in <String>['planta_baja', 'planta_alta', 'exterior', 'patio_maniobras']) {
      c.selectView(id);
      expect(c.unplacedInView, isEmpty);
      counts.add(c.placedInView.length);
    }
    expect(counts, <int>[7, 6, 3, 5]);
    c.dispose();
  });

  test('lugares inactivos, sin coordenadas y sin plano', () async {
    final source = FakeMapPlacesSource(<MapPlace>[
      testPlace('a'),
      testPlace('inactivo', active: false),
      testPlace('sin-x', x: null),
      testPlace('fuera', y: 1.5),
      testPlace('sin-zona', zone: 'otra', floor: null),
    ]);
    final c = CampusMapController(source: source, initialViewId: 'planta_baja');
    await c.load();
    expect(c.places.map((p) => p.qrCode), isNot(contains('inactivo')));
    expect(c.placedInView.map((p) => p.qrCode).toList(), <String>['a']);
    expect(c.unplacedInView.map((p) => p.qrCode).toSet(), <String>{'sin-x', 'fuera'});
    expect(c.placesWithoutPlan.map((p) => p.qrCode).toList(), <String>['sin-zona']);
    c.dispose();
  });

  test('error de la fuente: sin datos locales, mensaje y reintento', () async {
    final source = FakeMapPlacesSource(<MapPlace>[testPlace('a')])
      ..error = Exception('sin red');
    final c = CampusMapController(source: source, initialViewId: 'planta_baja');
    await c.load();
    expect(c.status, MapLoadStatus.error);
    expect(c.places, isEmpty);
    expect(c.placedInView, isEmpty);
    expect(c.errorMessage, contains('conexión'));
    source.error = null;
    await c.load();
    expect(c.status, MapLoadStatus.ready);
    expect(c.placedInView.length, 1);
    expect(source.calls, 2);
    c.dispose();
  });

  test('error de permisos de PostgREST', () async {
    final source = FakeMapPlacesSource(<MapPlace>[])
      ..error = const PostgrestException(message: 'denied', code: '42501');
    final c = CampusMapController(source: source);
    await c.load();
    expect(c.errorMessage, contains('permisos'));
    c.dispose();
  });

  test('cambiar de vista conserva o limpia la selección según corresponda', () async {
    final pb = testPlace('pb');
    final pa = testPlace('pa', floor: 1);
    final c = CampusMapController(
      source: FakeMapPlacesSource(<MapPlace>[pb, pa]),
      initialViewId: 'planta_baja',
    );
    await c.load();
    c.selectPlace(c.placedInView.single);
    expect(c.selectedPlace!.qrCode, 'pb');
    c.selectView('planta_alta');
    expect(c.selectedPlace, isNull);
    c.selectView('no-existe');
    expect(c.view.id, 'planta_alta');
    c.dispose();
  });

  test('ocultar marcadores no altera lugares ni coordenadas', () async {
    final c = CampusMapController(source: const DemoMapPlacesSource(), initialViewId: 'planta_baja');
    await c.load();
    final antes = c.placedInView.map((p) => '${p.qrCode}:${p.mapX},${p.mapY}').toList();
    expect(c.markersVisible, isTrue);
    c.toggleMarkers();
    expect(c.markersVisible, isFalse);
    expect(c.placedInView.map((p) => '${p.qrCode}:${p.mapX},${p.mapY}').toList(), antes);
    c.toggleMarkers();
    expect(c.markersVisible, isTrue);
    c.dispose();
  });
}
