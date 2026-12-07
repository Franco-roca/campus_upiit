import 'dart:async';

import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/map/data/campus_map_views.dart';
import 'package:campus_upiit_mobile/features/map/data/map_demo_coordinates.dart';
import 'package:campus_upiit_mobile/features/map/pages/campus_map_slot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// [PlacesController] simulado para estados que el modo demostración no
/// produce (modo conectado, errores, datos desactualizados). Nunca toca
/// Supabase: hereda del controlador real y sustituye solo la lectura de lugares.
class FakePlacesController extends PlacesController {
  FakePlacesController({
    List<Place> places = const <Place>[],
    bool loaded = true,
    bool loading = false,
    String? error,
  })  : _lugares = places,
        _cargado = loaded,
        _cargando = loading,
        _fallo = error,
        super(localSeed: () => const <Place>[]);

  List<Place> _lugares;
  bool _cargado;
  bool _cargando;
  String? _fallo;
  int refreshCalls = 0;

  /// Lo que hará el próximo [refresh] (por defecto, nada).
  FutureOr<void> Function()? onRefresh;

  @override
  List<Place> get places => List<Place>.unmodifiable(_lugares);
  @override
  bool get hasLoaded => _cargado;
  @override
  bool get isLoading => _cargando;
  @override
  String? get errorMessage => _fallo;

  @override
  Place? findById(String id) {
    for (final p in _lugares) {
      if (p.id == id) return p;
    }
    return null;
  }

  @override
  Place? findByQrCode(String qrCode) {
    final clean = qrCode.trim();
    for (final p in _lugares) {
      if (p.qrCode == clean) return p;
    }
    return null;
  }

  @override
  Future<void> refresh({bool silent = false}) async {
    refreshCalls++;
    await onRefresh?.call();
  }

  /// Cambia el estado y avisa a los oyentes, como haría el controlador real.
  void emit({List<Place>? places, bool? loaded, bool? loading, String? error, bool clearError = false}) {
    if (places != null) _lugares = places;
    if (loaded != null) _cargado = loaded;
    if (loading != null) _cargando = loading;
    if (error != null) _fallo = error;
    if (clearError) _fallo = null;
    notifyListeners();
  }
}

Place testPlace(
  String qr, {
  String zone = 'edificio_principal',
  int? floor = 0,
  double? x = 0.5,
  double? y = 0.5,
  bool active = true,
  String category = 'laboratorio',
}) {
  final fecha = DateTime.utc(2026, 12, 1);
  return Place(
    id: 'id-$qr',
    qrCode: qr,
    name: 'Lugar $qr',
    description: 'Descripción de $qr',
    category: category,
    zone: zone,
    building: zone == 'edificio_principal' ? 'principal' : null,
    floor: floor,
    mapX: x,
    mapY: y,
    active: active,
    createdAt: fecha,
    updatedAt: fecha,
  );
}

/// Los 21 lugares de demostración de Sprint 2 con las coordenadas del mapa.
List<Place> demoPlaces() => buildDemoPlacesWithMapCoordinates();

/// Controlador REAL de Sprint 2 en modo demostración, ya cargado.
Future<PlacesController> loadedDemoController(WidgetTester tester) async {
  final controller = PlacesController(localSeed: buildDemoPlacesWithMapCoordinates);
  final carga = controller.refresh();
  await tester.pump(const Duration(milliseconds: 200));
  await carga;
  return controller;
}

/// Plano simulado: evita cargar SVG en las pruebas de interacción.
Widget fakePlan(BuildContext context, CampusMapView view) =>
    const ColoredBox(color: Color(0xFFFFFFFF));

Future<void> setPhoneSize(WidgetTester tester, {Size size = const Size(390, 844)}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

Future<void> pumpMap(
  WidgetTester tester,
  PlacesController controller, {
  MapPlaceSelectedCallback? onPlaceSelected,
  ThemeData? theme,
  bool isDemo = true,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(
        body: CampusMapSlot(
          placesController: controller,
          planBuilder: fakePlan,
          onPlaceSelected: onPlaceSelected,
          isDemo: isDemo,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> selectView(WidgetTester tester, String viewId) async {
  final chip = find.byKey(ValueKey<String>('map-view-chip-$viewId'));
  // El selector es desplazable: en pantallas estrechas hay fichas fuera de vista.
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}
