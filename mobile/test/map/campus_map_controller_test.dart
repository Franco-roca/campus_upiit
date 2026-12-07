import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/map/data/campus_map_views.dart';
import 'package:campus_upiit_mobile/features/map/data/map_demo_coordinates.dart';
import 'package:campus_upiit_mobile/features/map/state/campus_map_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'map_test_helpers.dart';

void main() {
  test('modo demostración: 21 lugares del controlador compartido, 7/6/3/5 y vista general', () async {
    final places = PlacesController(localSeed: buildDemoPlacesWithMapCoordinates);
    final c = CampusMapController(places: places, isDemo: true);
    expect(c.view.id, CampusMapViews.generalId);
    expect(c.status, MapLoadStatus.loading);
    await places.refresh();
    expect(c.status, MapLoadStatus.ready);
    expect(c.isDemo, isTrue);
    expect(places.places.length, 21);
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

  test('lugares inactivos, sin coordenadas y sin plano', () {
    final places = FakePlacesController(places: <Place>[
      testPlace('a'),
      testPlace('inactivo', active: false),
      testPlace('sin-x', x: null),
      testPlace('fuera', y: 1.5),
      testPlace('sin-zona', zone: 'otra', floor: null),
    ]);
    final c = CampusMapController(places: places, isDemo: false, initialViewId: 'planta_baja');
    expect(c.placedInView.map((p) => p.qrCode).toList(), <String>['a']);
    expect(c.unplacedInView.map((p) => p.qrCode).toSet(), <String>{'sin-x', 'fuera'});
    expect(c.placesWithoutPlan.map((p) => p.qrCode).toList(), <String>['sin-zona']);
    expect(c.placesInView.map((p) => p.qrCode), isNot(contains('inactivo')));
    c.dispose();
  });

  test('modo conectado: error sin datos, datos desactualizados y reintento delegado', () async {
    final places = FakePlacesController(places: const <Place>[], loaded: true, error: 'sin red');
    final c = CampusMapController(places: places, isDemo: false, initialViewId: 'planta_baja');
    expect(c.status, MapLoadStatus.error);
    expect(c.placedInView, isEmpty, reason: 'no hay respaldo local en modo conectado');
    places.onRefresh = () => places.emit(places: <Place>[testPlace('a')], clearError: true);
    await c.retry();
    expect(places.refreshCalls, 1);
    expect(c.status, MapLoadStatus.ready);
    expect(c.placedInView.length, 1);
    // Falla una actualización posterior: se conservan los datos reales anteriores.
    places.emit(error: 'sin red');
    expect(c.status, MapLoadStatus.stale);
    expect(c.placedInView.length, 1);
    c.dispose();
  });

  test('estado de carga mientras el controlador compartido no ha cargado', () {
    final places = FakePlacesController(loaded: false, loading: true);
    final c = CampusMapController(places: places, isDemo: false);
    expect(c.status, MapLoadStatus.loading);
    places.emit(loaded: true, loading: false, places: <Place>[testPlace('a')]);
    expect(c.status, MapLoadStatus.ready);
    c.dispose();
  });

  test('los marcadores se actualizan cuando cambian los lugares compartidos', () {
    final places = FakePlacesController(places: <Place>[testPlace('a')]);
    final c = CampusMapController(places: places, isDemo: false, initialViewId: 'planta_baja');
    var avisos = 0;
    c.addListener(() => avisos++);
    places.emit(places: <Place>[testPlace('a'), testPlace('b', x: 0.2, y: 0.2)]);
    expect(avisos, 1);
    expect(c.placedInView.map((p) => p.qrCode).toList(), <String>['a', 'b']);
    // Un lugar seleccionado que desaparece (p. ej. desactivado) se deselecciona.
    c.selectPlace(places.findById('id-b'));
    places.emit(places: <Place>[testPlace('a')]);
    expect(c.selectedPlace, isNull);
    c.dispose();
  });

  test('cambiar de vista conserva o limpia la selección según corresponda', () {
    final places = FakePlacesController(places: <Place>[testPlace('pb'), testPlace('pa', floor: 1)]);
    final c = CampusMapController(places: places, isDemo: false, initialViewId: 'planta_baja');
    c.selectPlace(c.placedInView.single);
    expect(c.selectedPlace!.qrCode, 'pb');
    c.selectView('planta_alta');
    expect(c.selectedPlace, isNull);
    c.selectView('no-existe');
    expect(c.view.id, 'planta_alta');
    c.dispose();
  });

  test('ocultar marcadores no altera lugares ni coordenadas', () async {
    final places = PlacesController(localSeed: buildDemoPlacesWithMapCoordinates);
    await places.refresh();
    final c = CampusMapController(places: places, isDemo: true, initialViewId: 'planta_baja');
    final antes = c.placedInView.map((p) => '${p.qrCode}:${p.mapX},${p.mapY}').toList();
    expect(c.markersVisible, isTrue);
    c.toggleMarkers();
    expect(c.markersVisible, isFalse);
    expect(c.placedInView.map((p) => '${p.qrCode}:${p.mapX},${p.mapY}').toList(), antes);
    c.toggleMarkers();
    expect(c.markersVisible, isTrue);
    c.dispose();
  });

  test('enfocar un lugar abre su plano, lo selecciona y muestra los marcadores', () {
    final places = FakePlacesController(places: <Place>[testPlace('pa', floor: 1), testPlace('sin', x: null)]);
    final c = CampusMapController(places: places, isDemo: false);
    c.toggleMarkers();
    expect(c.focusOn(places.findById('id-pa')!), isTrue);
    expect(c.view.id, 'planta_alta');
    expect(c.selectedPlace!.qrCode, 'pa');
    expect(c.markersVisible, isTrue);
    expect(c.focusToken, 1);
    expect(c.focusOn(places.findById('id-sin')!), isFalse, reason: 'sin coordenadas no se enfoca');
    c.dispose();
  });

  test('liberar el mapa no libera ni reinicia el controlador compartido', () async {
    final places = PlacesController(localSeed: buildDemoPlacesWithMapCoordinates);
    await places.refresh();
    final c = CampusMapController(places: places, isDemo: true);
    c.dispose();
    // El controlador compartido sigue utilizable y con sus datos.
    expect(places.places.length, 21);
    var avisos = 0;
    places.addListener(() => avisos++);
    places.setQuery('lab');
    expect(avisos, greaterThan(0));
  });
}
