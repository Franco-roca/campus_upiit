import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/place_detail_page.dart';
import 'package:campus_upiit_mobile/features/map/data/campus_map_views.dart';
import 'package:campus_upiit_mobile/features/map/data/map_geometry.dart';
import 'package:campus_upiit_mobile/features/map/pages/campus_map_slot.dart';
import 'package:campus_upiit_mobile/features/map/widgets/campus_plan_viewer.dart';
import 'package:campus_upiit_mobile/features/map/widgets/map_marker.dart';
import 'package:campus_upiit_mobile/features/map/widgets/map_zoom_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'map_test_helpers.dart';

final Finder _viewer = find.byKey(const ValueKey<String>('map-interactive-viewer'));
Finder _marker(String qr) => find.byKey(ValueKey<String>('map-marker-$qr'));

Matrix4 _matrix(WidgetTester tester) =>
    tester.widget<InteractiveViewer>(_viewer).transformationController!.value;

/// Punta esperada del marcador en coordenadas globales, calculada de forma
/// independiente a partir del tamaño del visor y la matriz de zoom.
Offset _expectedTip(WidgetTester tester, String viewId, Place place) {
  final origin = tester.getTopLeft(_viewer);
  final layout = PlanLayout.fit(
    tester.getSize(_viewer),
    CampusMapViews.byId(viewId)!.viewBox,
    padding: CampusPlanViewer.padding,
  );
  return origin +
      MatrixUtils.transformPoint(_matrix(tester), layout.project(place.mapX!, place.mapY!));
}

Offset _tip(WidgetTester tester, String qr) {
  final rect = tester.getRect(_marker(qr));
  return Offset(rect.center.dx, rect.bottom);
}

void _expectClose(Offset a, Offset b) {
  expect(a.dx, closeTo(b.dx, 0.01));
  expect(a.dy, closeTo(b.dy, 0.01));
}

late List<Place> _all;

Place _demo(String qr) => _all.firstWhere((p) => p.qrCode == qr);

void main() {
  setUpAll(() async {
    _all = demoPlaces();
  });

  testWidgets('vista inicial: mapa general sin marcadores y aviso de demostración', (tester) async {
    await setPhoneSize(tester);
    await pumpMap(tester, await loadedDemoController(tester));
    for (final view in CampusMapViews.all) {
      expect(find.text(view.title), findsOneWidget);
    }
    expect(find.byKey(const ValueKey<String>('map-plan-campus_general')), findsOneWidget);
    expect(find.byType(MapMarker), findsNothing);
    expect(find.byKey(const ValueKey<String>('map-demo-badge')), findsOneWidget);
    expect(find.text('Toca una zona del mapa para abrir su plano.'), findsOneWidget);
  });

  testWidgets('navegación táctil desde las cuatro zonas del mapa general', (tester) async {
    await setPhoneSize(tester);
    await pumpMap(tester, await loadedDemoController(tester));
    const expected = <String, int>{'planta_baja': 7, 'planta_alta': 6, 'exterior': 3, 'patio_maniobras': 5};
    final general = CampusMapViews.byId(CampusMapViews.generalId)!;
    for (final hotspot in general.hotspots) {
      await selectView(tester, CampusMapViews.generalId);
      final canvas = tester.getRect(find.byKey(const ValueKey<String>('map-plan-canvas')));
      final scale = canvas.width / general.viewBox.width;
      // Centro de la zona (las cuatro zonas no se solapan).
      final point = Offset(hotspot.left + hotspot.width / 2, hotspot.top + hotspot.height / 2);
      expect(hotspotAt(general, point)!.targetViewId, hotspot.targetViewId);
      await tester.tapAt(canvas.topLeft + point * scale);
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey<String>('map-plan-${hotspot.targetViewId}')), findsOneWidget);
      expect(find.byType(MapMarker), findsNWidgets(expected[hotspot.targetViewId]!));
    }
  });

  testWidgets('cambio de vista con los selectores y 21 marcadores en total', (tester) async {
    await setPhoneSize(tester);
    await pumpMap(tester, await loadedDemoController(tester));
    var total = 0;
    for (final id in <String>['planta_baja', 'planta_alta', 'exterior', 'patio_maniobras']) {
      await selectView(tester, id);
      expect(find.byKey(ValueKey<String>('map-plan-$id')), findsOneWidget);
      total += tester.widgetList(find.byType(MapMarker)).length;
    }
    expect(total, 21);
    await selectView(tester, CampusMapViews.generalId);
    expect(find.byType(MapMarker), findsNothing);
  });

  testWidgets('los marcadores se anclan por la punta con zoom y desplazamiento', (tester) async {
    await setPhoneSize(tester);
    await pumpMap(tester, await loadedDemoController(tester));
    await selectView(tester, 'planta_baja');
    final fisica = _demo('lab-fisica');
    final lobby = _demo('lobby');

    _expectClose(_tip(tester, 'lab-fisica'), _expectedTip(tester, 'planta_baja', fisica));
    final sizeBefore = tester.getSize(_marker('lobby'));

    await tester.tap(find.byKey(const ValueKey<String>('map-zoom-in')));
    await tester.pumpAndSettle();
    expect(_matrix(tester).getMaxScaleOnAxis(), closeTo(CampusPlanViewer.zoomStep, 1e-9));
    _expectClose(_tip(tester, 'lab-fisica'), _expectedTip(tester, 'planta_baja', fisica));
    _expectClose(_tip(tester, 'lobby'), _expectedTip(tester, 'planta_baja', lobby));
    expect(tester.getSize(_marker('lobby')), sizeBefore, reason: 'tamaño constante con zoom');

    final before = _tip(tester, 'lobby');
    await tester.dragFrom(tester.getTopLeft(_viewer) + const Offset(30, 30), const Offset(40, 50));
    await tester.pumpAndSettle();
    expect(_tip(tester, 'lobby'), isNot(before));
    _expectClose(_tip(tester, 'lobby'), _expectedTip(tester, 'planta_baja', lobby));

    await tester.tap(find.byKey(const ValueKey<String>('map-zoom-out')));
    await tester.pumpAndSettle();
    _expectClose(_tip(tester, 'lobby'), _expectedTip(tester, 'planta_baja', lobby));

    await tester.tap(find.byKey(const ValueKey<String>('map-zoom-reset')));
    await tester.pumpAndSettle();
    expect(_matrix(tester).getMaxScaleOnAxis(), 1.0);
    _expectClose(_tip(tester, 'lab-fisica'), _expectedTip(tester, 'planta_baja', fisica));
  });

  testWidgets('el plano ocupa el viewBox completo sin deformarse en varios tamaños', (tester) async {
    for (final size in const <Size>[Size(360, 640), Size(390, 844), Size(1024, 768), Size(844, 390), Size(740, 360)]) {
      await setPhoneSize(tester, size: size);
      await pumpMap(tester, await loadedDemoController(tester));
      for (final view in CampusMapViews.all) {
        await selectView(tester, view.id);
        final canvas = tester.getRect(find.byKey(const ValueKey<String>('map-plan-canvas')));
        final viewer = tester.getRect(_viewer);
        expect(canvas.width / canvas.height, closeTo(view.viewBox.aspectRatio, 1e-6));
        expect(viewer.contains(canvas.topLeft) && viewer.contains(canvas.bottomRight - const Offset(0.01, 0.01)), isTrue);
        for (final place in _all.where((p) => view.showsPlace(p.zone, p.floor))) {
          final tip = _tip(tester, place.qrCode);
          expect(canvas.inflate(0.01).contains(tip), isTrue, reason: '${place.qrCode} en $size');
          _expectClose(tip, _expectedTip(tester, view.id, place));
        }
      }
    }
  });

  testWidgets('seleccionar un marcador abre la ficha compartida y lo resalta', (tester) async {
    await setPhoneSize(tester);
    await pumpMap(tester, await loadedDemoController(tester));
    await selectView(tester, 'planta_baja');
    final normal = tester.getSize(_marker('lab-fisica'));
    await tester.tap(_marker('lab-fisica'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaceDetailPage), findsOneWidget);
    expect(find.text('Laboratorio de física'), findsWidgets);
    expect(find.text('Laboratorios'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('place-detail-open-map')), findsNothing,
        reason: 'desde el mapa no se ofrece "Ver en el mapa"');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(PlaceDetailPage), findsNothing);
    final selected = tester.getSize(_marker('lab-fisica'));
    expect(selected.height, greaterThan(normal.height));
    final pin = tester.widget<MapMarker>(find.descendant(of: _marker('lab-fisica'), matching: find.byType(MapMarker)));
    expect(pin.selected, isTrue);
    _expectClose(_tip(tester, 'lab-fisica'), _expectedTip(tester, 'planta_baja', _demo('lab-fisica')));
  });

  testWidgets('la acción al seleccionar se puede sustituir', (tester) async {
    await setPhoneSize(tester);
    Place? received;
    bool? demo;
    await pumpMap(tester, await loadedDemoController(tester), onPlaceSelected: (context, place, isDemo) {
      received = place;
      demo = isDemo;
    });
    await selectView(tester, 'exterior');
    await tester.tap(_marker('estacionamiento'));
    await tester.pumpAndSettle();
    expect(received?.qrCode, 'estacionamiento');
    expect(received?.id, startsWith('local-place-'), reason: 'mismo lugar del catálogo de Sprint 2');
    expect(demo, isTrue);
    expect(find.byType(PlaceDetailPage), findsNothing);
  });

  testWidgets('modo conectado con error: sin datos locales y con reintento', (tester) async {
    await setPhoneSize(tester);
    final places = FakePlacesController(error: 'No se pudo cargar la lista de instalaciones.');
    await pumpMap(tester, places, isDemo: false);
    expect(find.byKey(const ValueKey<String>('map-status-error')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('map-demo-badge')), findsNothing);
    await selectView(tester, 'planta_baja');
    expect(find.byType(MapMarker), findsNothing);
    places.onRefresh = () => places.emit(places: <Place>[testPlace('a')], clearError: true);
    await tester.tap(find.byKey(const ValueKey<String>('map-retry')));
    await tester.pumpAndSettle();
    expect(places.refreshCalls, 1);
    expect(find.byKey(const ValueKey<String>('map-status-error')), findsNothing);
    expect(find.byType(MapMarker), findsOneWidget);
  });

  testWidgets('datos desactualizados: se avisa y se conserva la lista real anterior', (tester) async {
    await setPhoneSize(tester);
    final places = FakePlacesController(places: <Place>[testPlace('a'), testPlace('b', x: 0.2, y: 0.3)]);
    await pumpMap(tester, places, isDemo: false);
    await selectView(tester, 'planta_baja');
    expect(find.byType(MapMarker), findsNWidgets(2));
    places.emit(error: 'sin red');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-status-stale')), findsOneWidget);
    expect(find.textContaining('podrían estar desactualizados'), findsOneWidget);
    expect(find.byType(MapMarker), findsNWidgets(2), reason: 'sin respaldo local, con los datos reales previos');
    places.onRefresh = () => places.emit(clearError: true);
    await tester.tap(find.byKey(const ValueKey<String>('map-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-status-stale')), findsNothing);
  });

  testWidgets('los marcadores se actualizan cuando cambian los lugares compartidos', (tester) async {
    await setPhoneSize(tester);
    final places = FakePlacesController(places: <Place>[testPlace('a')]);
    await pumpMap(tester, places, isDemo: false);
    await selectView(tester, 'planta_baja');
    expect(find.byType(MapMarker), findsOneWidget);
    places.emit(places: <Place>[testPlace('a'), testPlace('nuevo', x: 0.3, y: 0.7)]);
    await tester.pumpAndSettle();
    expect(find.byType(MapMarker), findsNWidgets(2));
    expect(_marker('nuevo'), findsOneWidget);
    places.emit(places: <Place>[testPlace('nuevo', x: 0.3, y: 0.7)]);
    await tester.pumpAndSettle();
    expect(_marker('a'), findsNothing);
  });

  testWidgets('estado de carga, lista vacía y lugares sin coordenadas', (tester) async {
    await setPhoneSize(tester);
    final places = FakePlacesController(loaded: false, loading: true);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: CampusMapSlot(placesController: places, planBuilder: fakePlan, isDemo: false)),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('map-status-loading')), findsOneWidget);
    places.emit(loaded: true, loading: false, places: <Place>[
      testPlace('con', x: 0.3, y: 0.3),
      testPlace('sin', x: null, y: null),
      testPlace('inactivo', active: false),
    ]);
    await tester.pumpAndSettle();

    await selectView(tester, 'planta_baja');
    expect(find.byType(MapMarker), findsOneWidget);
    expect(_marker('inactivo'), findsNothing);
    expect(find.text('1 lugar en este plano'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('map-unplaced')));
    await tester.pumpAndSettle();
    expect(find.text('Sin ubicación en el plano'), findsOneWidget);
    expect(find.text('Lugar sin'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await selectView(tester, 'exterior');
    expect(find.text('No hay lugares activos con ubicación en este plano.'), findsOneWidget);
  });

  testWidgets('la vista seleccionada se conserva al cambiar de pestaña', (tester) async {
    await setPhoneSize(tester);
    final places = await loadedDemoController(tester);
    final tab = ValueNotifier<int>(0);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: ValueListenableBuilder<int>(
          valueListenable: tab,
          builder: (context, index, _) => IndexedStack(
            index: index,
            children: <Widget>[
              CampusMapSlot(placesController: places, planBuilder: fakePlan, isDemo: true),
              const Center(child: Text('Otra pestaña')),
            ],
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await selectView(tester, 'planta_alta');
    tab.value = 1;
    await tester.pumpAndSettle();
    tab.value = 0;
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-plan-planta_alta')), findsOneWidget);
    expect(find.byType(MapMarker), findsNWidgets(6));
  });

  testWidgets('los controles de zoom van en una franja bajo el plano, sin taparlo', (tester) async {
    for (final size in const <Size>[Size(360, 640), Size(844, 390)]) {
      await setPhoneSize(tester, size: size);
      await pumpMap(tester, await loadedDemoController(tester));
      await selectView(tester, 'planta_baja');
      final bar = tester.getRect(find.byKey(const ValueKey<String>('map-zoom-bar')));
      final viewer = tester.getRect(_viewer);
      expect(bar.overlaps(viewer.deflate(0.01)), isFalse, reason: '$size: los controles no tapan el plano');
      expect(find.text('100 %'), findsOneWidget);
      for (final place in _all.where((p) => p.zone == 'edificio_principal' && p.floor == 0)) {
        expect(tester.getRect(_marker(place.qrCode)).overlaps(bar), isFalse, reason: place.qrCode);
      }
      await tester.tap(find.byKey(const ValueKey<String>('map-zoom-in')));
      await tester.pumpAndSettle();
      expect(find.text('160 %'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey<String>('map-zoom-reset')));
      await tester.pumpAndSettle();
      expect(find.text('100 %'), findsOneWidget);
    }
  });

  testWidgets('planos horizontales: ajuste completo inicial, sin recorte ni deformación, con zoom', (tester) async {
    for (final size in const <Size>[Size(390, 844), Size(844, 390)]) {
      await setPhoneSize(tester, size: size);
      await pumpMap(tester, await loadedDemoController(tester));
      for (final id in <String>['campus_general', 'exterior', 'patio_maniobras']) {
        await selectView(tester, id);
        final view = CampusMapViews.byId(id)!;
        final canvas = tester.getRect(find.byKey(const ValueKey<String>('map-plan-canvas')));
        final viewer = tester.getRect(_viewer);
        expect(_matrix(tester).getMaxScaleOnAxis(), 1.0, reason: '$id $size: vista inicial completa');
        expect(canvas.width / canvas.height, closeTo(view.viewBox.aspectRatio, 1e-6));
        expect(viewer.inflate(0.01).contains(canvas.topLeft) && viewer.inflate(0.01).contains(canvas.bottomRight), isTrue);
        // El plano completo usa todo el ancho o todo el alto disponible (menos el margen).
        final fillsWidth = (canvas.width - (viewer.width - 2 * CampusPlanViewer.padding)).abs() < 0.01;
        final fillsHeight = (canvas.height - (viewer.height - 2 * CampusPlanViewer.padding)).abs() < 0.01;
        expect(fillsWidth || fillsHeight, isTrue, reason: '$id $size');
        await tester.tap(find.byKey(const ValueKey<String>('map-zoom-in')));
        await tester.pumpAndSettle();
        expect(_matrix(tester).getMaxScaleOnAxis(), greaterThan(1.0));
      }
    }
  });

  testWidgets('en áreas bajas y anchas los controles van en una columna lateral', (tester) async {
    await setPhoneSize(tester, size: const Size(800, 300));
    await pumpMap(tester, await loadedDemoController(tester));
    await selectView(tester, 'patio_maniobras');
    final bar = tester.getRect(find.byKey(const ValueKey<String>('map-zoom-bar')));
    final viewer = tester.getRect(_viewer);
    expect(bar.left, greaterThanOrEqualTo(viewer.right - 0.01));
    expect(bar.width, closeTo(MapZoomControls.sideWidth, 0.01));
    expect(CampusPlanViewer.usesSideControls(const Size(760, 200)), isTrue);
    expect(CampusPlanViewer.usesSideControls(const Size(360, 500)), isFalse);
    final canvas = tester.getRect(find.byKey(const ValueKey<String>('map-plan-canvas')));
    expect(canvas.width / canvas.height, closeTo(CampusMapViews.byId('patio_maniobras')!.viewBox.aspectRatio, 1e-6));
    for (final place in _all.where((p) => p.zone == 'patio_maniobras')) {
      _expectClose(_tip(tester, place.qrCode), _expectedTip(tester, 'patio_maniobras', place));
      expect(tester.getRect(_marker(place.qrCode)).overlaps(bar), isFalse);
    }
    await tester.tap(find.byKey(const ValueKey<String>('map-zoom-in')));
    await tester.pumpAndSettle();
    expect(_matrix(tester).getMaxScaleOnAxis(), closeTo(CampusPlanViewer.zoomStep, 1e-9));
  });

  testWidgets('pantalla de teléfono en horizontal: ningún control recortado', (tester) async {
    // Área típica del mapa con la barra superior y la navegación de Sprint 2 (760 × 360 dp).
    for (final size in const <Size>[Size(760, 250), Size(640, 200)]) {
      await setPhoneSize(tester, size: size);
      await pumpMap(tester, await loadedDemoController(tester));
      await selectView(tester, 'planta_baja');
      final bar = tester.getRect(find.byKey(const ValueKey<String>('map-zoom-bar')));
      final pantalla = Offset.zero & size;
      expect(pantalla.inflate(0.01).contains(bar.topLeft) && pantalla.inflate(0.01).contains(bar.bottomRight), isTrue, reason: '$size');
      for (final k in <String>['map-zoom-in', 'map-zoom-out', 'map-zoom-reset', 'map-markers-toggle']) {
        final r = tester.getRect(find.byKey(ValueKey<String>(k)));
        expect(bar.inflate(0.01).contains(r.topLeft) && bar.inflate(0.01).contains(r.bottomRight), isTrue, reason: '$k en $size');
        // En el área real del teléfono el área táctil es completa; en áreas aún más
        // bajas la rejilla se reduce un poco en lugar de recortar botones.
        final minimo = size.height >= 250 ? 39.9 : 36.0;
        expect(r.width, greaterThanOrEqualTo(minimo), reason: '$k: área táctil en $size');
        expect(r.height, greaterThanOrEqualTo(minimo), reason: '$k: área táctil en $size');
      }
    }
  });

  testWidgets('marcadores adaptados a planos pequeños: anclaje, tamaño constante y área táctil', (tester) async {
    expect(CampusPlanViewer.markerScaleFor(const Size(330, 380)), 1.0);
    expect(CampusPlanViewer.markerScaleFor(const Size(330, 104)), 0.6);
    expect(CampusPlanViewer.markerScaleFor(const Size(330, 183)), closeTo(183 / 260, 1e-9));
    await setPhoneSize(tester);
    await pumpMap(tester, await loadedDemoController(tester));
    // Patio en vertical: plano horizontal pequeño -> marcadores reducidos
    await selectView(tester, 'patio_maniobras');
    final canvas = tester.getRect(find.byKey(const ValueKey<String>('map-plan-canvas')));
    final escala = CampusPlanViewer.markerScaleFor(canvas.size);
    expect(escala, lessThan(1.0));
    final pin = tester.widget<MapMarker>(find.descendant(of: _marker('salones'), matching: find.byType(MapMarker)));
    expect(pin.scale, escala);
    final caja = tester.getSize(_marker('salones'));
    expect(caja.width, greaterThanOrEqualTo(MapMarker.minHitSize));
    expect(caja.height, greaterThanOrEqualTo(MapMarker.minHitSize));
    for (final p in _all.where((p) => p.zone == 'patio_maniobras')) {
      _expectClose(_tip(tester, p.qrCode), _expectedTip(tester, 'patio_maniobras', p));
    }
    await tester.tap(find.byKey(const ValueKey<String>('map-zoom-in')));
    await tester.pumpAndSettle();
    expect(tester.getSize(_marker('salones')), caja, reason: 'tamaño constante con zoom');
    _expectClose(_tip(tester, 'salones'), _expectedTip(tester, 'patio_maniobras', _demo('salones')));
    // Un marcador pequeño sigue siendo seleccionable
    await tester.tap(_marker('salones'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaceDetailPage), findsOneWidget);
    expect(find.text('Salones'), findsWidgets);
  });

  testWidgets('mostrar y ocultar marcadores solo cambia su visibilidad', (tester) async {
    await setPhoneSize(tester);
    await pumpMap(tester, await loadedDemoController(tester));
    expect(find.byKey(const ValueKey<String>('map-markers-toggle')), findsNothing, reason: 'no en el mapa general');
    await selectView(tester, 'planta_baja');
    final antes = {for (final p in _all.where((p) => p.zone == 'edificio_principal' && p.floor == 0)) p.qrCode: _tip(tester, p.qrCode)};
    expect(find.byType(MapMarker), findsNWidgets(7));
    await tester.tap(find.byKey(const ValueKey<String>('map-markers-toggle')));
    await tester.pumpAndSettle();
    expect(find.byType(MapMarker), findsNothing);
    expect(find.byTooltip('Mostrar marcadores'), findsOneWidget);
    expect(find.text('7 lugares en este plano'), findsOneWidget, reason: 'los datos no cambian');
    // Se mantiene al cambiar de plano y vuelve a mostrarse en la misma posición
    await selectView(tester, 'planta_alta');
    expect(find.byType(MapMarker), findsNothing);
    await selectView(tester, 'planta_baja');
    await tester.tap(find.byKey(const ValueKey<String>('map-markers-toggle')));
    await tester.pumpAndSettle();
    expect(find.byType(MapMarker), findsNWidgets(7));
    for (final e in antes.entries) {
      _expectClose(_tip(tester, e.key), e.value);
    }
    await selectView(tester, CampusMapViews.generalId);
    expect(find.byKey(const ValueKey<String>('map-markers-toggle')), findsNothing);
  });
}
