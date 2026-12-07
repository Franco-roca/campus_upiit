// Prueba de integración en dispositivo físico: app completa (modo demostración),
// SVG reales, gestos y mediciones de tiempo. Ejecutar con:
//   flutter drive --profile --driver=test_driver/integration_test.dart \
//     --target=integration_test/mapa_dispositivo_test.dart -d <dispositivo>
// No usa backend: sin .env real la app trabaja con datos de demostración.
import 'package:campus_upiit_mobile/features/map/data/campus_map_views.dart';
import 'package:campus_upiit_mobile/features/map/data/map_geometry.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/place_detail_page.dart';
import 'package:campus_upiit_mobile/features/map/data/map_demo_coordinates.dart';
import 'package:campus_upiit_mobile/features/map/widgets/campus_plan_viewer.dart';
import 'package:campus_upiit_mobile/features/map/widgets/map_marker.dart';
import 'package:campus_upiit_mobile/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Los 21 lugares de demostración de Sprint 2 con las coordenadas del mapa.
final _lugaresDemo = buildDemoPlacesWithMapCoordinates();

final Finder _viewer = find.byKey(const ValueKey<String>('map-interactive-viewer'));
Finder _marker(String qr) => find.byKey(ValueKey<String>('map-marker-$qr'));
Matrix4 _matrix(WidgetTester t) =>
    t.widget<InteractiveViewer>(_viewer).transformationController!.value;

/// El SVG terminó de cargarse cuando vector_graphics sustituye el marcador de
/// posición por su widget de dibujo (tipos privados del paquete).
bool _svgListo(WidgetTester t) => t.any(find.byWidgetPredicate((w) {
      final n = w.runtimeType.toString();
      return n.contains('RawPicture') || n.contains('RawVectorGraphic');
    }));

Future<int> _esperarPlano(WidgetTester t, Stopwatch reloj) async {
  for (var i = 0; i < 600; i++) {
    await t.pump(const Duration(milliseconds: 16));
    if (_svgListo(t)) return reloj.elapsedMilliseconds;
  }
  return -1;
}

Future<void> _elegirVista(WidgetTester t, String id) async {
  final ficha = find.byKey(ValueKey<String>('map-view-chip-$id'));
  await t.ensureVisible(ficha);
  await t.pumpAndSettle();
  await t.tap(ficha);
}

Offset _puntaEsperada(WidgetTester t, String vista, String qr) {
  final lugar = _lugaresDemo.firstWhere((p) => p.qrCode == qr);
  final layout = PlanLayout.fit(
    t.getSize(_viewer),
    CampusMapViews.byId(vista)!.viewBox,
    padding: CampusPlanViewer.padding,
  );
  return t.getTopLeft(_viewer) +
      MatrixUtils.transformPoint(_matrix(t), layout.project(lugar.mapX!, lugar.mapY!));
}

Offset _punta(WidgetTester t, String qr) {
  final r = t.getRect(_marker(qr));
  return Offset(r.center.dx, r.bottom);
}

/// En el dispositivo los temporizadores corren en tiempo real: pumpAndSettle no
/// espera, por ejemplo, el retardo del inicio de sesión de demostración.
Future<void> _esperar(WidgetTester t, Finder f, {int maxMs = 15000}) async {
  final reloj = Stopwatch()..start();
  while (reloj.elapsedMilliseconds < maxMs) {
    await t.pump(const Duration(milliseconds: 50));
    if (t.any(f)) {
      await t.pumpAndSettle();
      return;
    }
  }
  final visibles = t.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? w.textSpan?.toPlainText() ?? '').where((x) => x.isNotEmpty).toList();
  final campos = t.widgetList<EditableText>(find.byType(EditableText)).map((e) => e.controller.text).toList();
  debugPrint('TEXTOS VISIBLES: $visibles');
  debugPrint('CAMPOS: $campos');
  fail('No apareció ${f.describeMatch(Plurality.one)} en $maxMs ms');
}

Future<void> _ocultarTeclado(WidgetTester t) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await t.pumpAndSettle();
}

void _cerca(Offset a, Offset b, String motivo) {
  expect((a - b).distance, lessThan(0.5), reason: motivo);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.reportData = <String, dynamic>{};
  final tiempos = <String, int>{};
  final resultados = <String, Object>{};

  testWidgets('mapa interactivo y app de Sprint 2 en el dispositivo', (t) async {
    // En el dispositivo, enterText necesita el sustituto de entrada de texto de
    // Flutter; si no, el texto va al teclado real y los campos quedan vacíos.
    t.testTextInput.register();
    addTearDown(t.testTextInput.unregister);
    final inicio = Stopwatch()..start();
    app.main();
    await _esperar(t, find.text('Iniciar sesión'));
    tiempos['inicio_hasta_login_ms'] = inicio.elapsedMilliseconds;

    // Inicio de sesión de demostración
    final campos = find.byType(TextFormField);
    await t.enterText(campos.at(0), 'visitante@campus.test');
    await t.enterText(campos.at(1), 'password123');
    await _ocultarTeclado(t);
    await t.tap(find.text('Continuar'));
    await _esperar(t, find.text('Explorar'));

    // Eventos (Sprint 2)
    await t.tap(find.textContaining('Próximos eventos'));
    await _esperar(t, find.text('Recorrido guiado de bienvenida por laboratorios'));

    // Mapa: vista inicial general, sin marcadores
    var reloj = Stopwatch()..start();
    await t.tap(find.text('Mapa'));
    tiempos['plano_campus_general_ms'] = await _esperarPlano(t, reloj);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-plan-campus_general')), findsOneWidget);
    expect(find.byType(MapMarker), findsNothing);

    // Las cuatro zonas táctiles del mapa general
    final general = CampusMapViews.byId(CampusMapViews.generalId)!;
    const esperados = <String, int>{'planta_baja': 7, 'planta_alta': 6, 'exterior': 3, 'patio_maniobras': 5};
    for (final zona in general.hotspots) {
      await _elegirVista(t, CampusMapViews.generalId);
      await t.pumpAndSettle();
      final lienzo = t.getRect(find.byKey(const ValueKey<String>('map-plan-canvas')));
      final escala = lienzo.width / general.viewBox.width;
      reloj = Stopwatch()..start();
      await t.tapAt(lienzo.topLeft + Offset(zona.left + zona.width / 2, zona.top + zona.height / 2) * escala);
      tiempos['plano_${zona.targetViewId}_primera_carga_ms'] = await _esperarPlano(t, reloj);
      await t.pumpAndSettle();
      expect(find.byKey(ValueKey<String>('map-plan-${zona.targetViewId}')), findsOneWidget);
      final n = t.widgetList(find.byType(MapMarker)).length;
      resultados['marcadores_${zona.targetViewId}'] = n;
      expect(n, esperados[zona.targetViewId], reason: zona.targetViewId);
      // Anclaje exacto de todos los marcadores de la vista
      for (final p in _lugaresDemo.where((p) => CampusMapViews.byId(zona.targetViewId)!.showsPlace(p.zone, p.floor))) {
        _cerca(_punta(t, p.qrCode), _puntaEsperada(t, zona.targetViewId, p.qrCode), p.qrCode);
      }
    }

    // Planta baja: selección y ficha
    await _elegirVista(t, 'planta_baja');
    await t.pumpAndSettle();
    final tamNormal = t.getSize(_marker('lobby'));
    await t.tap(_marker('lab-fisica'));
    await t.pumpAndSettle();
    // Ficha compartida del catálogo (Sprint 2), sin "Ver en el mapa" desde el mapa.
    expect(find.byType(PlaceDetailPage), findsOneWidget);
    expect(find.text('Laboratorio de física'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('place-detail-open-map')), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byType(PlaceDetailPage), findsNothing);

    // Zoom, pellizco y desplazamiento, con resumen de tiempos de cuadro
    await binding.traceAction(() async {
      for (var i = 0; i < 2; i++) {
        await t.tap(find.byKey(const ValueKey<String>('map-zoom-in')));
        await t.pumpAndSettle();
      }
      expect(_matrix(t).getMaxScaleOnAxis(), closeTo(CampusPlanViewer.zoomStep * CampusPlanViewer.zoomStep, 1e-6));
      _cerca(_punta(t, 'lab-fisica'), _puntaEsperada(t, 'planta_baja', 'lab-fisica'), 'zoom botones');
      expect(t.getSize(_marker('lobby')), tamNormal, reason: 'tamaño constante');
      for (final d in const <Offset>[Offset(-120, -80), Offset(90, 140), Offset(-60, 40)]) {
        await t.dragFrom(t.getTopLeft(_viewer) + const Offset(40, 40), d);
        await t.pumpAndSettle();
        _cerca(_punta(t, 'lab-fisica'), _puntaEsperada(t, 'planta_baja', 'lab-fisica'), 'desplazamiento');
      }
      await t.tap(find.byKey(const ValueKey<String>('map-zoom-reset')));
      await t.pumpAndSettle();
      // Pellizco con dos dedos (entrada sintética inyectada en Flutter)
      // Zona sin marcadores (Salón 101 / Pasillo 2) para que ningún dedo caiga en un marcador.
      final v = t.getRect(_viewer);
      final c = v.topLeft + Offset(v.width * 0.35, v.height * 0.27);
      final dedo1 = await t.startGesture(c - const Offset(40, 0), pointer: 11);
      final dedo2 = await t.startGesture(c + const Offset(40, 0), pointer: 12);
      for (var i = 1; i <= 10; i++) {
        await dedo1.moveTo(c - Offset(40.0 + 8 * i, 0));
        await dedo2.moveTo(c + Offset(40.0 + 8 * i, 0));
        await t.pump(const Duration(milliseconds: 16));
      }
      await dedo1.up();
      await dedo2.up();
      await t.pumpAndSettle();
      final escala = _matrix(t).getMaxScaleOnAxis();
      resultados['escala_tras_pellizco'] = double.parse(escala.toStringAsFixed(2));
      expect(escala, greaterThan(1.5), reason: 'el pellizco amplía');
      _cerca(_punta(t, 'lobby'), _puntaEsperada(t, 'planta_baja', 'lobby'), 'pellizco');
      expect(t.getSize(_marker('lobby')), tamNormal, reason: 'tamaño constante tras pellizco');
      await t.tap(find.byKey(const ValueKey<String>('map-zoom-reset')));
      await t.pumpAndSettle();
    }, reportKey: 'zoom_desplazamiento_pellizco');

    // Cambios repetidos de plano (20) con resumen de tiempos de cuadro
    await binding.traceAction(() async {
      final ids = <String>['planta_baja', 'planta_alta', 'exterior', 'patio_maniobras', 'campus_general'];
      final reloj2 = Stopwatch()..start();
      for (var i = 0; i < 20; i++) {
        await _elegirVista(t, ids[i % ids.length]);
        await t.pumpAndSettle();
      }
      tiempos['20_cambios_de_plano_ms'] = reloj2.elapsedMilliseconds;
    }, reportKey: 'cambios_de_plano');

    // Conservación de la vista al cambiar de pestaña
    await _elegirVista(t, 'planta_alta');
    await t.pumpAndSettle();
    await t.tap(find.text('Tú'));
    await t.pumpAndSettle();
    expect(find.text('Visitante UPIIT'), findsOneWidget);
    await t.tap(find.text('Mapa'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-plan-planta_alta')), findsOneWidget);
    expect(find.byType(MapMarker), findsNWidgets(6));

    // Mostrar y ocultar marcadores (solo visibilidad)
    await _elegirVista(t, 'planta_baja');
    await t.pumpAndSettle();
    final puntaLobby = _punta(t, 'lobby');
    await t.tap(find.byKey(const ValueKey<String>('map-markers-toggle')));
    await t.pumpAndSettle();
    expect(find.byType(MapMarker), findsNothing);
    await t.tap(find.byKey(const ValueKey<String>('map-markers-toggle')));
    await t.pumpAndSettle();
    expect(find.byType(MapMarker), findsNWidgets(7));
    _cerca(_punta(t, 'lobby'), puntaLobby, 'misma posición tras ocultar y mostrar');
    await _elegirVista(t, CampusMapViews.generalId);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-markers-toggle')), findsNothing);

    // Orientación horizontal (la app rota; no se tocan ajustes del sistema)
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[DeviceOrientation.landscapeLeft]);
    for (var i = 0; i < 100 && t.view.physicalSize.width < t.view.physicalSize.height; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.pumpAndSettle();
    final pantalla = Offset.zero & (t.view.physicalSize / t.view.devicePixelRatio);
    resultados['horizontal_dp'] = '${pantalla.width.round()}x${pantalla.height.round()}';
    expect(pantalla.width, greaterThan(pantalla.height));
    for (final vista in <String>['planta_baja', 'patio_maniobras']) {
      await _elegirVista(t, vista);
      await t.pumpAndSettle();
      final barra = t.getRect(find.byKey(const ValueKey<String>('map-zoom-bar')));
      expect(pantalla.inflate(0.5).contains(barra.topLeft) && pantalla.inflate(0.5).contains(barra.bottomRight), isTrue, reason: 'barra de controles visible');
      for (final k in <String>['map-zoom-in', 'map-zoom-out', 'map-zoom-reset', 'map-markers-toggle']) {
        final r = t.getRect(find.byKey(ValueKey<String>(k)));
        expect(barra.inflate(0.5).contains(r.topLeft) && barra.inflate(0.5).contains(r.bottomRight), isTrue, reason: '$k no recortado ($vista)');
        expect(r.shortestSide, greaterThanOrEqualTo(39.5), reason: '$k área táctil ($vista)');
      }
      for (final p in _lugaresDemo.where((p) => CampusMapViews.byId(vista)!.showsPlace(p.zone, p.floor))) {
        _cerca(_punta(t, p.qrCode), _puntaEsperada(t, vista, p.qrCode), '${p.qrCode} en horizontal');
      }
    }
    final pequeno = find.descendant(of: _marker('salones'), matching: find.byType(MapMarker));
    resultados['escala_marcador_patio_horizontal'] = double.parse(t.widget<MapMarker>(pequeno).scale.toStringAsFixed(2));
    await t.tap(_marker('salones'));
    await t.pumpAndSettle();
    expect(find.byType(PlaceDetailPage), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[DeviceOrientation.portraitUp]);
    for (var i = 0; i < 100 && t.view.physicalSize.width > t.view.physicalSize.height; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[]);
    await t.pumpAndSettle();
    await _elegirVista(t, 'planta_alta');
    await t.pumpAndSettle();

    // Tema oscuro y regreso al tema del dispositivo
    await t.tap(find.text('Tú'));
    await t.pumpAndSettle();
    await t.tap(find.text('Apariencia'));
    await t.pumpAndSettle();
    await t.tap(find.text('Modo oscuro'));
    await t.pumpAndSettle();
    expect(Theme.of(t.element(find.text('Visitante UPIIT'))).brightness, Brightness.dark);
    await t.tap(find.text('Mapa'));
    await t.pumpAndSettle();
    expect(find.byType(MapMarker), findsNWidgets(6));
    await t.tap(find.text('Tú'));
    await t.pumpAndSettle();
    await t.tap(find.text('Apariencia'));
    await t.pumpAndSettle();
    await t.tap(find.text('Usar tema del dispositivo'));
    await t.pumpAndSettle();

    // Cierre de sesión y nuevo inicio
    await t.scrollUntilVisible(find.text('Cerrar sesión'), 120);
    await t.tap(find.text('Cerrar sesión'));
    await t.pumpAndSettle();
    await t.tap(find.text('Salir'));
    await _esperar(t, find.text('Iniciar sesión'));
    await t.enterText(find.byType(TextFormField).at(0), 'visitante@campus.test');
    await t.enterText(find.byType(TextFormField).at(1), 'password123');
    await _ocultarTeclado(t);
    await t.tap(find.text('Continuar'));
    await _esperar(t, find.text('Explorar'));
    await t.tap(find.text('Mapa'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-plan-campus_general')), findsOneWidget);

    binding.reportData!['tiempos'] = tiempos;
    binding.reportData!['resultados'] = resultados;
  });
}
