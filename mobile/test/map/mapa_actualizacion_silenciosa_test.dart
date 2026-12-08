// El mapa refleja los errores de actualización del PlacesController real en
// modo conectado simulado (fuente inyectada, sin Supabase).
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/map/data/map_demo_coordinates.dart';
import 'package:campus_upiit_mobile/features/map/widgets/map_marker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'map_test_helpers.dart';

Map<String, dynamic> _fila(String qr, double x, double y) => <String, dynamic>{
  'id': 'real-$qr',
  'name': 'Lugar $qr',
  'category': 'laboratorio',
  'qr_code': qr,
  'active': true,
  'zone': 'edificio_principal',
  'building': 'principal',
  'floor': 0,
  'map_x': x,
  'map_y': y,
};

void main() {
  testWidgets('fallo silencioso: aviso de datos desactualizados, reintento y limpieza', (tester) async {
    await setPhoneSize(tester);
    var falla = false;
    final places = PlacesController(
      localSeed: buildDemoPlacesWithMapCoordinates,
      placesQuery: () async {
        if (falla) throw Exception('sin red');
        return <Map<String, dynamic>>[_fila('a', 0.3, 0.3), _fila('b', 0.6, 0.6)];
      },
    );
    await places.refresh();
    await pumpMap(tester, places, isDemo: false);
    await selectView(tester, 'planta_baja');
    expect(find.byType(MapMarker), findsNWidgets(2));
    expect(find.byKey(const ValueKey<String>('map-status-stale')), findsNothing);

    falla = true;
    await places.refresh(silent: true); // p. ej. Realtime o volver a la app
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-status-stale')), findsOneWidget);
    expect(find.byType(MapMarker), findsNWidgets(2), reason: 'última lista real, sin datos locales');

    falla = false;
    await tester.tap(find.byKey(const ValueKey<String>('map-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey<String>('map-status-stale')), findsNothing);
    expect(find.byType(MapMarker), findsNWidgets(2));
  });

  testWidgets('sin datos previos: error con reintento y sin los 21 lugares locales', (tester) async {
    await setPhoneSize(tester);
    final places = PlacesController(
      localSeed: buildDemoPlacesWithMapCoordinates,
      placesQuery: () async => throw Exception('sin red'),
    );
    await places.refresh(silent: true);
    await pumpMap(tester, places, isDemo: false);
    expect(find.byKey(const ValueKey<String>('map-status-error')), findsOneWidget);
    await selectView(tester, 'planta_baja');
    expect(find.byType(MapMarker), findsNothing);
    expect(places.places, isEmpty);
  });
}
