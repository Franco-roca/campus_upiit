import 'dart:async';

import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/features/map/data/campus_map_views.dart';
import 'package:campus_upiit_mobile/features/map/data/map_geometry.dart';
import 'package:campus_upiit_mobile/features/map/data/map_place.dart';
import 'package:campus_upiit_mobile/features/map/data/map_places_source.dart';
import 'package:campus_upiit_mobile/features/map/pages/campus_map_slot.dart';
import 'package:campus_upiit_mobile/features/map/widgets/campus_plan_viewer.dart';
import 'package:campus_upiit_mobile/features/map/widgets/map_marker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'map_test_helpers.dart';

final Finder _viewer = find.byKey(const ValueKey<String>('map-interactive-viewer'));
Finder _marker(String qr) => find.byKey(ValueKey<String>('map-marker-$qr'));

Matrix4 _matrix(WidgetTester tester) =>
    tester.widget<InteractiveViewer>(_viewer).transformationController!.value;

/// Punta esperada del marcador en coordenadas globales, calculada de forma
/// independiente a partir del tamaño del visor y la matriz de zoom.
Offset _expectedTip(WidgetTester tester, String viewId, MapPlace place) {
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

late List<MapPlace> _all;

MapPlace _demo(String qr) => _all.firstWhere((p) => p.qrCode == qr);

void main() {
  setUpAll(() async {
    _all = await const DemoMapPlacesSource().loadActivePlaces();
  });

  testWidgets('vista inicial: mapa general sin marcadores y aviso de demostración', (tester) async {
    await setPhoneSize(tester);
    await pumpMap(tester, const DemoMapPlacesSource());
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
    await pumpMap(tester, const DemoMapPlacesSource());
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
    await pumpMap(tester, const DemoMapPlacesSource());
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
    await pumpMap(tester, const DemoMapPlacesSource());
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
      await pumpMap(tester, const DemoMapPlacesSource());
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

  testWidgets('seleccionar un marcador abre la ficha provisional y lo resalta', (tester) async {
    await setPhoneSize(tester);
    await pumpMap(tester, const DemoMapPlacesSource());
    await selectView(tester, 'planta_baja');
    final normal = tester.getSize(_marker('lab-fisica'));
    await tester.tap(_marker('lab-fisica'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-place-preview')), findsOneWidget);
    expect(find.text('Laboratorio de física'), findsOneWidget);
    expect(find.text('Laboratorio'), findsOneWidget);
    expect(find.text('Edificio principal · planta baja'), findsOneWidget);
    expect(find.text('Ficha provisional del mapa · datos de demostración'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-place-preview')), findsNothing);
    final selected = tester.getSize(_marker('lab-fisica'));
    expect(selected.height, greaterThan(normal.height));
    final pin = tester.widget<MapMarker>(find.descendant(of: _marker('lab-fisica'), matching: find.byType(MapMarker)));
    expect(pin.selected, isTrue);
    _expectClose(_tip(tester, 'lab-fisica'), _expectedTip(tester, 'planta_baja', _demo('lab-fisica')));
  });

  testWidgets('la ficha está desacoplada: se puede sustituir por otra acción', (tester) async {
    await setPhoneSize(tester);
    MapPlace? received;
    bool? demo;
    await pumpMap(tester, const DemoMapPlacesSource(), onPlaceSelected: (context, place, isDemo) {
      received = place;
      demo = isDemo;
    });
    await selectView(tester, 'exterior');
    await tester.tap(_marker('estacionamiento'));
    await tester.pumpAndSettle();
    expect(received?.qrCode, 'estacionamiento');
    expect(demo, isTrue);
    expect(find.byKey(const ValueKey<String>('map-place-preview')), findsNothing);
  });

  testWidgets('modo conectado con error: sin datos locales y con reintento', (tester) async {
    await setPhoneSize(tester);
    final source = FakeMapPlacesSource(<MapPlace>[testPlace('a')])..error = Exception('timeout');
    await pumpMap(tester, source);
    expect(find.byKey(const ValueKey<String>('map-status-error')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('map-demo-badge')), findsNothing);
    await selectView(tester, 'planta_baja');
    expect(find.byType(MapMarker), findsNothing);
    source.error = null;
    await tester.tap(find.byKey(const ValueKey<String>('map-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-status-error')), findsNothing);
    expect(find.byType(MapMarker), findsOneWidget);
  });

  testWidgets('estado de carga, lista vacía y lugares sin coordenadas', (tester) async {
    await setPhoneSize(tester);
    final source = FakeMapPlacesSource(<MapPlace>[
      testPlace('con', x: 0.3, y: 0.3),
      testPlace('sin', x: null, y: null),
      testPlace('inactivo', active: false),
    ])..gate = Completer<void>();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: CampusMapSlot(source: source, planBuilder: fakePlan)),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey<String>('map-status-loading')), findsOneWidget);
    source.gate!.complete();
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
    final tab = ValueNotifier<int>(0);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: Scaffold(
        body: ValueListenableBuilder<int>(
          valueListenable: tab,
          builder: (context, index, _) => IndexedStack(
            index: index,
            children: const <Widget>[
              CampusMapSlot(source: DemoMapPlacesSource(), planBuilder: fakePlan),
              Center(child: Text('Otra pestaña')),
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
      await pumpMap(tester, const DemoMapPlacesSource());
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
      await pumpMap(tester, const DemoMapPlacesSource());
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
    await pumpMap(tester, const DemoMapPlacesSource());
    await selectView(tester, 'patio_maniobras');
    final bar = tester.getRect(find.byKey(const ValueKey<String>('map-zoom-bar')));
    final viewer = tester.getRect(_viewer);
    expect(bar.left, greaterThanOrEqualTo(viewer.right - 0.01));
    expect(bar.width, closeTo(40, 0.01));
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
}
