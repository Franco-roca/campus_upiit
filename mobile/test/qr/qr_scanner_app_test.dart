// Escáner dentro de la app completa (modo demostración): acceso desde el botón
// QR de AppShell, mismo PlacesController y cierre de sesión. En el entorno de
// pruebas no hay cámara: la real (mobile_scanner) muestra su error
// recuperable y se usa la entrada manual. Ninguna prueba es una lectura física.
import 'package:campus_upiit_mobile/core/theme/theme_controller.dart';
import 'package:campus_upiit_mobile/features/auth/services/auth_controller.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/place_detail_page.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/events/services/events_controller.dart';
import 'package:campus_upiit_mobile/features/map/data/map_demo_coordinates.dart';
import 'package:campus_upiit_mobile/features/map/pages/campus_map_slot.dart';
import 'package:campus_upiit_mobile/features/map/pages/qr_scanner_page.dart';
import 'package:campus_upiit_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../map/map_test_helpers.dart';

Future<PlacesController> _abrirApp(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final preferences = AppPreferencesController();
  await preferences.load();
  final auth = AuthController();
  await auth.initialize();
  final places = PlacesController(localSeed: buildDemoPlacesWithMapCoordinates);
  await tester.pumpWidget(
    CampusUpiitApp(
      preferencesController: preferences,
      authController: auth,
      eventsController: EventsController(preferences: preferences),
      placesController: places,
    ),
  );
  await tester.pumpAndSettle();
  await _iniciarSesion(tester);
  return places;
}

Future<void> _iniciarSesion(WidgetTester tester) async {
  final campos = find.byType(TextFormField);
  await tester.enterText(campos.at(0), 'visitante@campus.test');
  await tester.enterText(campos.at(1), 'password123');
  await tester.tap(find.text('Continuar'));
  await tester.pumpAndSettle();
  expect(find.text('Explorar'), findsOneWidget);
}

/// Con la cámara real iniciándose (indicador animado) pumpAndSettle no termina.
Future<void> _avanzar(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> _abrirEscaner(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Escanear código QR'));
  await _avanzar(tester);
  expect(find.byType(QrScannerPage), findsOneWidget);
}

Future<void> _escribir(WidgetTester tester, String texto) async {
  await tester.tap(find.byKey(const ValueKey<String>('qr-manual-button')));
  await _avanzar(tester);
  await tester.enterText(
    find.byKey(const ValueKey<String>('qr-manual-field')),
    texto,
  );
  await tester.tap(find.byKey(const ValueKey<String>('qr-manual-submit')));
  await _avanzar(tester);
}

void main() {
  testWidgets(
    'el botón QR de AppShell abre el escáner con el mismo PlacesController',
    (tester) async {
      await setPhoneSize(tester);
      final places = await _abrirApp(tester);
      await _abrirEscaner(tester);
      final escaner = tester.widget<QrScannerPage>(find.byType(QrScannerPage));
      final mapa = tester.widget<CampusMapSlot>(
        find.byType(CampusMapSlot, skipOffstage: false),
      );
      expect(identical(escaner.placesController, places), isTrue);
      expect(identical(mapa.placesController, places), isTrue);
      // Sin cámara en el entorno de pruebas: la cámara real no llega a funcionar,
      // pero la pantalla no se bloquea y la entrada manual sigue disponible.
      expect(
        find.byKey(const ValueKey<String>('qr-manual-button')).hitTestable(),
        findsOneWidget,
      );
      await _escribir(tester, 'ventanillas');
      expect(find.byType(PlaceDetailPage), findsOneWidget);
      expect(
        identical(
          tester
              .widget<PlaceDetailPage>(find.byType(PlaceDetailPage))
              .controller,
          places,
        ),
        isTrue,
      );
      await tester.pageBack();
      await _avanzar(tester);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(QrScannerPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'cierre de sesión: el escáner de la nueva sesión usa los lugares recargados',
    (tester) async {
      await setPhoneSize(tester);
      final places = await _abrirApp(tester);
      await _abrirEscaner(tester);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(QrScannerPage), findsNothing);
      await tester.tap(find.text('Tú'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Cerrar sesión'), 120);
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salir'));
      await tester.pumpAndSettle();
      expect(places.places, isEmpty);
      expect(find.byType(QrScannerPage), findsNothing);
      await _iniciarSesion(tester);
      await _abrirEscaner(tester);
      expect(
        identical(
          tester
              .widget<QrScannerPage>(find.byType(QrScannerPage))
              .placesController,
          places,
        ),
        isTrue,
      );
      await _escribir(tester, 'lab-fisica');
      expect(find.byType(PlaceDetailPage), findsOneWidget);
      expect(
        identical(
          tester
              .widget<PlaceDetailPage>(find.byType(PlaceDetailPage))
              .initialPlace,
          places.findByQrCode('lab-fisica'),
        ),
        isTrue,
      );
    },
  );
}
