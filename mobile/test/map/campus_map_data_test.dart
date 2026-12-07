import 'dart:ui';

import 'package:campus_upiit_mobile/features/catalog/data/local_seed_places.dart';
import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/map/data/campus_map_views.dart';
import 'package:campus_upiit_mobile/features/map/data/map_demo_coordinates.dart';
import 'package:campus_upiit_mobile/features/map/data/map_geometry.dart';
import 'package:campus_upiit_mobile/features/map/data/place_map_extension.dart';
import 'package:flutter_test/flutter_test.dart';

import 'map_test_helpers.dart';

void main() {
  group('Configuración de las cinco vistas', () {
    test('orden, mapa general inicial y solo de navegación', () {
      expect(
        CampusMapViews.all.map((v) => v.id).toList(),
        <String>['campus_general', 'planta_baja', 'planta_alta', 'exterior', 'patio_maniobras'],
      );
      final general = CampusMapViews.byId(CampusMapViews.generalId)!;
      expect(general.navigationOnly, isTrue);
      expect(general.expectedPlaces, 0);
      expect(general.showsPlace('edificio_principal', 0), isFalse);
      for (final view in CampusMapViews.all) {
        expect(view.asset, 'assets/maps/${view.id}.svg');
      }
    });

    test('viewBox congelados y zona/planta de cada plano', () {
      String vb(String id) {
        final b = CampusMapViews.byId(id)!.viewBox;
        return '${b.x} ${b.y} ${b.width} ${b.height}';
      }

      expect(vb('campus_general'), '0.0 0.0 920.0 630.0');
      expect(vb('planta_baja'), '0.0 0.0 640.0 740.0');
      expect(vb('planta_alta'), '0.0 0.0 640.0 780.0');
      expect(vb('exterior'), '0.0 0.0 1000.0 560.0');
      expect(vb('patio_maniobras'), '0.0 0.0 1000.0 320.0');
      expect(CampusMapViews.forPlace('edificio_principal', 0)!.id, 'planta_baja');
      expect(CampusMapViews.forPlace('edificio_principal', 1)!.id, 'planta_alta');
      expect(CampusMapViews.forPlace('exterior', null)!.id, 'exterior');
      expect(CampusMapViews.forPlace('patio_maniobras', null)!.id, 'patio_maniobras');
      expect(CampusMapViews.forPlace(null, null), isNull);
      expect(CampusMapViews.forPlace('edificio_principal', 2), isNull);
    });

    test('las cuatro zonas táctiles del mapa general llevan a los cuatro planos', () {
      final general = CampusMapViews.byId(CampusMapViews.generalId)!;
      expect(
        general.hotspots.map((h) => h.targetViewId).toSet(),
        <String>{'planta_baja', 'planta_alta', 'exterior', 'patio_maniobras'},
      );
      expect(hotspotAt(general, const Offset(477, 270))!.targetViewId, 'planta_baja');
      expect(hotspotAt(general, const Offset(477, 215))!.targetViewId, 'planta_alta');
      expect(hotspotAt(general, const Offset(200, 100))!.targetViewId, 'patio_maniobras');
      expect(hotspotAt(general, const Offset(700, 400))!.targetViewId, 'exterior');
      expect(hotspotAt(general, const Offset(880, 600)), isNull);
    });
  });

  group('Coordenadas de demostración sobre el catálogo de Sprint 2', () {
    test('21 correspondencias por qr_code, 7 / 6 / 3 / 5 y coordenadas definitivas', () {
      final locales = buildLocalSeedPlaces();
      final enriquecidos = buildDemoPlacesWithMapCoordinates();
      expect(enriquecidos.length, 21);
      expect(enriquecidos.map((p) => p.qrCode).toSet().length, 21);
      expect(CampusMapViews.fallbackCoordinates.keys.toSet(), enriquecidos.map((p) => p.qrCode).toSet());
      int count(String id) => enriquecidos
          .where((p) => CampusMapViews.byId(id)!.showsPlace(p.zone, p.floor))
          .length;
      expect(
        <int>[count('planta_baja'), count('planta_alta'), count('exterior'), count('patio_maniobras')],
        <int>[7, 6, 3, 5],
      );
      for (var i = 0; i < locales.length; i++) {
        final antes = locales[i];
        final despues = enriquecidos[i];
        // Se conservan los identificadores y demás campos de Sprint 2.
        expect(despues.id, antes.id);
        expect(despues.id.startsWith('local-place-'), isTrue);
        expect(despues.name, antes.name);
        expect(despues.description, antes.description);
        expect(despues.category, antes.category);
        expect(despues.zone, antes.zone);
        expect(despues.building, antes.building);
        expect(despues.floor, antes.floor);
        expect(despues.active, antes.active);
        expect(despues.imageUrl, antes.imageUrl);
        expect(despues.modelUrl, antes.modelUrl);
        // Solo se añaden map_x/map_y, las definitivas.
        expect(antes.mapX, isNull);
        expect(<double>[despues.mapX!, despues.mapY!], CampusMapViews.fallbackCoordinates[despues.qrCode]);
        expect(despues.canShowOnMap, isTrue, reason: despues.qrCode);
      }
      final fisica = enriquecidos.firstWhere((p) => p.qrCode == 'lab-fisica');
      expect(fisica.mapX, 0.574295);
      expect(fisica.mapY, 0.526728);
    });

    test('falla ante qr_code repetidos o coordenadas sin lugar', () {
      final uno = testPlace('a');
      expect(() => withDemoMapCoordinates(<Place>[uno, uno], coordinates: const <String, List<double>>{}), throwsStateError);
      expect(
        () => withDemoMapCoordinates(<Place>[uno], coordinates: const <String, List<double>>{'no-existe': <double>[0.1, 0.1]}),
        throwsStateError,
      );
      // Sin coordenada para un lugar: se conserva tal cual (no se inventa).
      final sin = withDemoMapCoordinates(<Place>[testPlace('b', x: null, y: null)], coordinates: const <String, List<double>>{});
      expect(sin.single.mapX, isNull);
    });

    test('solo el modo demostración usa las coordenadas locales', () async {
      // El controlador real de Sprint 2 consulta localSeed únicamente sin conexión.
      final demo = PlacesController(localSeed: buildDemoPlacesWithMapCoordinates);
      await demo.refresh();
      expect(demo.places.length, 21);
      expect(demo.places.every((p) => p.hasValidMapPosition), isTrue);
      // En modo conectado (simulado) los lugares sin coordenadas siguen sin ellas.
      final conectado = FakePlacesController(places: <Place>[testPlace('real', x: null, y: null)]);
      expect(conectado.places.single.hasValidMapPosition, isFalse);
      expect(conectado.places.single.canShowOnMap, isFalse);
    });
  });

  group('Proyección de coordenadas normalizadas', () {
    const vb = CampusMapViewBox(0, 0, 640, 740);

    test('el viewBox completo se ajusta sin deformarse y centrado', () {
      final layout = PlanLayout.fit(const Size(400, 400), vb, padding: 10);
      expect(layout.canvas.height, closeTo(380, 1e-9));
      expect(layout.canvas.width, closeTo(380 * 640 / 740, 1e-9));
      expect(layout.canvas.center.dx, closeTo(200, 1e-9));
      expect(layout.canvas.center.dy, closeTo(200, 1e-9));
      expect(layout.canvas.width / layout.canvas.height, closeTo(vb.aspectRatio, 1e-12));
    });

    test('esquinas, centro y regreso a unidades del viewBox', () {
      final layout = PlanLayout.fit(const Size(1000, 500), vb);
      expect(layout.project(0, 0), layout.canvas.topLeft);
      expect(layout.project(1, 1), layout.canvas.bottomRight);
      expect(layout.project(0.5, 0.5), layout.canvas.center);
      final p = layout.project(0.574295, 0.526728);
      final back = layout.canvasToViewBox(p - layout.canvas.topLeft);
      expect(back.dx, closeTo(0.574295 * 640, 1e-9));
      expect(back.dy, closeTo(0.526728 * 740, 1e-9));
    });

    test('la relación de aspecto del área no altera la posición relativa', () {
      for (final size in const <Size>[Size(320, 900), Size(1200, 300), Size(390, 600)]) {
        final layout = PlanLayout.fit(size, vb, padding: 12);
        final p = layout.project(0.25, 0.75);
        expect((p.dx - layout.canvas.left) / layout.canvas.width, closeTo(0.25, 1e-12));
        expect((p.dy - layout.canvas.top) / layout.canvas.height, closeTo(0.75, 1e-12));
      }
    });
  });

  group('Extensión del mapa sobre Place', () {
    test('valida coordenadas y asocia la vista', () {
      final nulo = Place.fromMap(<String, dynamic>{
        'id': 'u1', 'name': '  ', 'category': null, 'qr_code': 'x', 'zone': 'exterior',
        'building': '', 'floor': null, 'map_x': null, 'map_y': 0.3, 'active': true,
      });
      expect(nulo.name, 'Lugar sin nombre');
      expect(nulo.hasValidMapPosition, isFalse);
      expect(nulo.mapView!.id, 'exterior');
      expect(nulo.canShowOnMap, isFalse);
      for (final bad in <List<num>>[<num>[-0.01, 0.5], <num>[0.5, 1.2], <num>[double.nan, 0.5]]) {
        final p = Place.fromMap(<String, dynamic>{'id': 'b', 'map_x': bad[0], 'map_y': bad[1]});
        expect(p.hasValidMapPosition, isFalse);
      }
      final inactivo = Place.fromMap(<String, dynamic>{
        'id': 'u2', 'name': 'Lobby', 'category': 'area_comun', 'qr_code': 'lobby',
        'zone': 'edificio_principal', 'building': 'principal', 'floor': 0,
        'map_x': 0, 'map_y': 1, 'active': false,
      });
      expect(inactivo.hasValidMapPosition, isTrue);
      expect(inactivo.mapView, isNull, reason: 'inactivo');
      expect(inactivo.canShowOnMap, isFalse);
      final sinPlano = testPlace('s', zone: 'otra', floor: null);
      expect(sinPlano.mapView, isNull);
      final general = CampusMapViews.byId(CampusMapViews.generalId)!;
      expect(placesForView(<Place>[testPlace('pb')], general), isEmpty);
      expect(placesForView(<Place>[testPlace('pb'), testPlace('pa', floor: 1), inactivo], CampusMapViews.byId('planta_baja')!).map((p) => p.qrCode), <String>['pb']);
    });
  });
}
