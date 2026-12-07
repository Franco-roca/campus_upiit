import 'dart:async';

import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/features/map/data/campus_map_views.dart';
import 'package:campus_upiit_mobile/features/map/data/map_place.dart';
import 'package:campus_upiit_mobile/features/map/data/map_places_source.dart';
import 'package:campus_upiit_mobile/features/map/pages/campus_map_slot.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fuente simulada: nunca toca Supabase.
class FakeMapPlacesSource extends MapPlacesSource {
  FakeMapPlacesSource(this.places, {this.isDemo = false});

  List<MapPlace> places;
  Object? error;
  Completer<void>? gate;
  int calls = 0;

  @override
  final bool isDemo;

  @override
  Future<List<MapPlace>> loadActivePlaces() async {
    calls++;
    if (gate != null) await gate!.future;
    final pending = error;
    if (pending != null) throw pending;
    return places;
  }
}

MapPlace testPlace(
  String qr, {
  String zone = 'edificio_principal',
  int? floor = 0,
  double? x = 0.5,
  double? y = 0.5,
  bool active = true,
  String category = 'laboratorio',
}) {
  return MapPlace(
    id: 'id-$qr',
    qrCode: qr,
    name: 'Lugar $qr',
    category: category,
    zone: zone,
    building: zone == 'edificio_principal' ? 'principal' : null,
    floor: floor,
    mapX: x,
    mapY: y,
    active: active,
  );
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
  MapPlacesSource source, {
  MapPlaceSelectedCallback? onPlaceSelected,
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.light,
      home: Scaffold(
        body: CampusMapSlot(
          source: source,
          planBuilder: fakePlan,
          onPlaceSelected: onPlaceSelected,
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
