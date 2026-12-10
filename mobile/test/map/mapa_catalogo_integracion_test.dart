// Integración del mapa con el catálogo compartido de Sprint 2: una sola fuente
// de datos, ficha compartida, favoritos, "Ver en el mapa" y sesión.
import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/core/theme/theme_controller.dart';
import 'package:campus_upiit_mobile/features/auth/services/auth_controller.dart';
import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/place_detail_page.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/saved_places_page.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/events/services/events_controller.dart';
import 'package:campus_upiit_mobile/features/explore/pages/explore_page.dart';
import 'package:campus_upiit_mobile/features/map/data/campus_map_views.dart';
import 'package:campus_upiit_mobile/features/map/data/map_demo_coordinates.dart';
import 'package:campus_upiit_mobile/features/map/data/map_geometry.dart';
import 'package:campus_upiit_mobile/features/map/data/place_map_extension.dart';
import 'package:campus_upiit_mobile/features/map/pages/campus_map_focus_page.dart';
import 'package:campus_upiit_mobile/features/map/pages/campus_map_slot.dart';
import 'package:campus_upiit_mobile/features/map/widgets/campus_plan_viewer.dart';
import 'package:campus_upiit_mobile/features/map/widgets/map_marker.dart';
import 'package:campus_upiit_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'map_test_helpers.dart';

final Finder _viewer = find.byKey(const ValueKey<String>('map-interactive-viewer'));
Finder _marker(String qr) => find.byKey(ValueKey<String>('map-marker-$qr'));
Matrix4 _matrix(WidgetTester t) =>
    t.widget<InteractiveViewer>(_viewer).transformationController!.value;

/// Registra los enganches como lo hace `main.dart` y los quita al terminar.
void _registrarEnganches() {
  PlaceDetailPage.mapLauncher = CampusMapFocusPage.open;
  PlaceDetailPage.canShowOnMap = (place) => place.canShowOnMap;
  addTearDown(() {
    PlaceDetailPage.mapLauncher = null;
    PlaceDetailPage.canShowOnMap = null;
  });
}

/// App completa de Sprint 2 (sesión de demostración) con un PlacesController
/// enriquecido con las coordenadas del mapa, como en `main.dart`.
Future<(PlacesController, AuthController)> _abrirApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final preferences = AppPreferencesController();
  await preferences.load();
  final auth = AuthController();
  await auth.initialize();
  final events = EventsController(preferences: preferences);
  final places = PlacesController(localSeed: buildDemoPlacesWithMapCoordinates);
  await tester.pumpWidget(CampusUpiitApp(
    preferencesController: preferences,
    authController: auth,
    eventsController: events,
    placesController: places,
  ));
  await tester.pumpAndSettle();
  await _iniciarSesion(tester);
  return (places, auth);
}

Future<void> _iniciarSesion(WidgetTester tester) async {
  final campos = find.byType(TextFormField);
  await tester.enterText(campos.at(0), 'visitante@campus.test');
  await tester.enterText(campos.at(1), 'password123');
  await tester.tap(find.text('Continuar'));
  await tester.pumpAndSettle();
  expect(find.text('Explorar'), findsOneWidget);
}

Future<void> _irAlMapa(WidgetTester tester) async {
  await tester.tap(find.text('Mapa'));
  await tester.pumpAndSettle();
}

Future<void> _abrirDesdeCatalogo(WidgetTester tester, String nombre) async {
  await tester.tap(find.text('Explorar'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, nombre);
  await tester.pumpAndSettle();
  await tester.tap(find.text(nombre).last);
  await tester.pumpAndSettle();
  expect(find.byType(PlaceDetailPage), findsOneWidget);
}

void main() {
  testWidgets('una sola fuente de datos: Explorar, Perfil y Mapa usan el mismo PlacesController', (tester) async {
    await setPhoneSize(tester);
    final (places, _) = await _abrirApp(tester);
    final mapa = tester.widget<CampusMapSlot>(find.byType(CampusMapSlot, skipOffstage: false));
    final explorar = tester.widget<ExplorePage>(find.byType(ExplorePage, skipOffstage: false));
    expect(identical(mapa.placesController, places), isTrue);
    expect(identical(explorar.placesController, places), isTrue);
    // Los 21 lugares del catálogo de Sprint 2 llevan las coordenadas del mapa.
    expect(places.places.length, 21);
    expect(places.places.every((p) => p.id.startsWith('local-place-') && p.hasValidMapPosition), isTrue);
    await _irAlMapa(tester);
    var total = 0;
    for (final id in <String>['planta_baja', 'planta_alta', 'exterior', 'patio_maniobras']) {
      await selectView(tester, id);
      total += tester.widgetList(find.byType(MapMarker)).length;
    }
    expect(total, 21);
  });

  testWidgets('favoritos compartidos: guardar desde el mapa, verlo en Perfil y quitarlo desde el catálogo', (tester) async {
    await setPhoneSize(tester);
    final (places, _) = await _abrirApp(tester);
    await _irAlMapa(tester);
    await selectView(tester, 'planta_baja');
    await tester.tap(_marker('lab-fisica'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaceDetailPage), findsOneWidget);
    await tester.tap(find.text('Guardar lugar'));
    await tester.pumpAndSettle();
    expect(find.text('Guardado'), findsOneWidget);
    final fisica = places.findByQrCode('lab-fisica')!;
    expect(places.isFavorite(fisica.id), isTrue);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Perfil -> Lugares guardados
    await tester.tap(find.text('Tú'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lugares guardados'));
    await tester.pumpAndSettle();
    expect(find.byType(SavedPlacesPage), findsOneWidget);
    expect(find.text('Laboratorio de física'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Catálogo: quitar de guardados
    await tester.tap(find.text('Explorar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Laboratorio de física');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Quitar de guardados'));
    await tester.pumpAndSettle();
    expect(places.isFavorite(fisica.id), isFalse);

    // El mapa ve el cambio en la misma ficha
    await _irAlMapa(tester);
    await tester.tap(_marker('lab-fisica'));
    await tester.pumpAndSettle();
    expect(find.text('Guardar lugar'), findsOneWidget);
  });

  testWidgets('el zoom y la vista se conservan al volver de la ficha', (tester) async {
    await setPhoneSize(tester);
    await _abrirApp(tester);
    await _irAlMapa(tester);
    await selectView(tester, 'planta_baja');
    await tester.tap(find.byKey(const ValueKey<String>('map-zoom-in')));
    await tester.pumpAndSettle();
    final antes = _matrix(tester).clone();
    await tester.tap(_marker('lab-fisica'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_matrix(tester), antes);
    expect(find.byKey(const ValueKey<String>('map-plan-planta_baja')), findsOneWidget);
  });

  testWidgets('Ver en el mapa: abre el plano, selecciona y enfoca el lugar, y Atrás vuelve a la ficha', (tester) async {
    await setPhoneSize(tester);
    _registrarEnganches();
    await _abrirApp(tester);
    await _abrirDesdeCatalogo(tester, 'Laboratorio de cómputo 2');
    final boton = find.byKey(const ValueKey<String>('place-detail-open-map'));
    expect(boton, findsOneWidget);
    await tester.ensureVisible(boton);
    await tester.tap(boton);
    await tester.pumpAndSettle();
    expect(find.byType(CampusMapFocusPage), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('map-plan-planta_alta')), findsOneWidget);
    final pin = tester.widget<MapMarker>(find.descendant(of: _marker('lab-computo-2'), matching: find.byType(MapMarker)));
    expect(pin.selected, isTrue);
    expect(_matrix(tester).getMaxScaleOnAxis(), closeTo(CampusPlanViewer.focusScale, 1e-9));
    final visor = tester.getRect(_viewer);
    final marcador = tester.getRect(_marker('lab-computo-2'));
    expect(visor.contains(marcador.topCenter) && visor.contains(marcador.bottomCenter - const Offset(0, 0.5)), isTrue);
    // Zoom y desplazamiento siguen disponibles
    await tester.tap(find.byKey(const ValueKey<String>('map-zoom-in')));
    await tester.pumpAndSettle();
    expect(_matrix(tester).getMaxScaleOnAxis(), greaterThan(CampusPlanViewer.focusScale));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(CampusMapFocusPage), findsNothing);
    expect(find.byType(PlaceDetailPage), findsOneWidget);
  });

  testWidgets('sin ciclos: desde el mapa enfocado la ficha no ofrece "Ver en el mapa"', (tester) async {
    await setPhoneSize(tester);
    _registrarEnganches();
    await _abrirApp(tester);
    await _abrirDesdeCatalogo(tester, 'Lobby');
    await tester.ensureVisible(find.byKey(const ValueKey<String>('place-detail-open-map')));
    await tester.tap(find.byKey(const ValueKey<String>('place-detail-open-map')));
    await tester.pumpAndSettle();
    await tester.tap(_marker('lab-fisica'));
    await tester.pumpAndSettle();
    expect(find.byType(PlaceDetailPage), findsOneWidget, reason: 'la ficha del catálogo queda debajo, fuera de escena');
    expect(find.byKey(const ValueKey<String>('place-detail-open-map')), findsNothing);
    // Atrás: ficha (Física) -> mapa enfocado -> ficha original (Lobby)
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(CampusMapFocusPage), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(CampusMapFocusPage), findsNothing);
    expect(find.text('Lobby'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('place-detail-open-map')), findsOneWidget);
  });

  testWidgets('"Ver en el mapa" solo aparece con enganches, lugar activo, coordenadas válidas y plano', (tester) async {
    await setPhoneSize(tester);
    Future<void> abrir(PlacesController c, Place p) async {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: PlaceDetailPage(controller: c, initialPlace: p)));
      await tester.pumpAndSettle();
    }

    final conCoords = testPlace('con');
    final sinCoords = testPlace('sin', x: null, y: null);
    final sinPlano = testPlace('otra', zone: 'otra', floor: null);
    final c = FakePlacesController(places: <Place>[conCoords, sinCoords, sinPlano]);
    final boton = find.byKey(const ValueKey<String>('place-detail-open-map'));
    await abrir(c, conCoords);
    expect(boton, findsNothing, reason: 'sin enganches registrados');
    _registrarEnganches();
    await abrir(c, conCoords);
    expect(boton, findsOneWidget);
    await abrir(c, sinCoords);
    expect(boton, findsNothing);
    await abrir(c, sinPlano);
    expect(boton, findsNothing);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: PlaceDetailPage(controller: c, initialPlace: conCoords, showMapAction: false),
    ));
    await tester.pumpAndSettle();
    expect(boton, findsNothing);
  });

  testWidgets('el enfoque deja visible el marcador de los 21 lugares, también cerca de los bordes', (tester) async {
    await setPhoneSize(tester);
    final places = await loadedDemoController(tester);
    for (final place in places.places) {
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: CampusMapFocusPage(controller: places, place: place, planBuilder: fakePlan, isDemo: true),
      ));
      await tester.pumpAndSettle();
      final vista = place.mapView!;
      expect(find.byKey(ValueKey<String>('map-plan-${vista.id}')), findsOneWidget, reason: place.qrCode);
      final visor = tester.getRect(_viewer);
      final caja = tester.getRect(_marker(place.qrCode));
      final punta = Offset(caja.center.dx, caja.bottom);
      expect(visor.inflate(0.5).contains(punta), isTrue, reason: '${place.qrCode}: punta visible');
      expect(caja.top, greaterThanOrEqualTo(visor.top - 0.5), reason: '${place.qrCode}: pin completo');
      // Anclaje exacto con el zoom de enfoque
      final layout = PlanLayout.fit(tester.getSize(_viewer), vista.viewBox, padding: CampusPlanViewer.padding);
      final esperado = tester.getTopLeft(_viewer) +
          MatrixUtils.transformPoint(_matrix(tester), layout.project(place.mapX!, place.mapY!));
      expect((punta - esperado).distance, lessThan(0.05), reason: place.qrCode);
    }
  });

  testWidgets('el mapa enfocado muestra el lugar aunque los marcadores estuvieran ocultos', (tester) async {
    await setPhoneSize(tester);
    final places = await loadedDemoController(tester);
    final lobby = places.findByQrCode('lobby')!;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: CampusMapFocusPage(controller: places, place: lobby, planBuilder: fakePlan, isDemo: true),
    ));
    await tester.pumpAndSettle();
    expect(_marker('lobby'), findsOneWidget);
    expect(find.byTooltip('Ocultar marcadores'), findsOneWidget);
  });

  testWidgets('cierre de sesión limpia el estado y un nuevo inicio vuelve a mostrar el mapa', (tester) async {
    await setPhoneSize(tester);
    final (places, _) = await _abrirApp(tester);
    await _irAlMapa(tester);
    await selectView(tester, 'planta_baja');
    expect(find.byType(MapMarker), findsNWidgets(7));
    await tester.tap(find.text('Tú'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Cerrar sesión'), 120);
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salir'));
    await tester.pumpAndSettle();
    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(places.places, isEmpty, reason: 'stopAndClear de Sprint 2 al cerrar sesión');
    expect(find.byType(CampusMapSlot, skipOffstage: false), findsNothing);
    await _iniciarSesion(tester);
    await _irAlMapa(tester);
    expect(find.byKey(const ValueKey<String>('map-plan-campus_general')), findsOneWidget);
    await selectView(tester, 'planta_baja');
    expect(find.byType(MapMarker), findsNWidgets(7));
    expect(places.places.length, 21);
    expect(CampusMapViews.byId('planta_baja'), isNotNull);
  });
  testWidgets('los enganches globales no retienen controladores: tras cerrar sesión usan el controlador vigente', (tester) async {
    await setPhoneSize(tester);
    _registrarEnganches();
    final (places, _) = await _abrirApp(tester);
    await _abrirDesdeCatalogo(tester, 'Lobby');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tú'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Cerrar sesión'), 120);
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salir'));
    await tester.pumpAndSettle();
    expect(places.places, isEmpty);
    await _iniciarSesion(tester);
    await _abrirDesdeCatalogo(tester, 'Lobby');
    final boton = find.byKey(const ValueKey<String>('place-detail-open-map'));
    await tester.ensureVisible(boton);
    await tester.tap(boton);
    await tester.pumpAndSettle();
    final foco = tester.widget<CampusMapFocusPage>(find.byType(CampusMapFocusPage));
    final mapa = tester.widget<CampusMapSlot>(
      find.descendant(of: find.byType(CampusMapFocusPage), matching: find.byType(CampusMapSlot)),
    );
    expect(identical(foco.controller, places), isTrue);
    expect(identical(mapa.placesController, places), isTrue);
    expect(identical(foco.place, places.findByQrCode('lobby')), isTrue, reason: 'lugar de la sesión vigente');
    expect(_marker('lobby'), findsOneWidget);
  });
}
