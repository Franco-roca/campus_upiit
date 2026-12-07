import 'package:campus_upiit_mobile/core/theme/theme_controller.dart';
import 'package:campus_upiit_mobile/features/auth/models/user_profile.dart';
import 'package:campus_upiit_mobile/features/auth/services/auth_controller.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/events/models/campus_event.dart';
import 'package:campus_upiit_mobile/features/events/services/events_controller.dart';
import 'package:campus_upiit_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Modelos de datos y campos opcionales (PostgreSQL)', () {
    test('UserProfile maneja nombres vacíos y calcula iniciales', () {
      final profile = UserProfile.fromMap(
        <String, dynamic>{
          'id': 'uuid-1',
          'name': '   ',
          'role': 'visitor',
          'active': true,
          'created_at': '2026-12-03T10:00:00Z',
        },
        email: 'visitante@campus.test',
      );

      expect(profile.name, 'Usuario');
      expect(profile.initials, 'U');
      expect(profile.isVisitor, isTrue);

      final twoWord = profile.copyWith(name: 'Zahir Pertupe');
      expect(twoWord.initials, 'ZP');
    });

    test('CampusEvent soporta place_id, end_date e image_url en NULL', () {
      final nullableEvent = CampusEvent.fromMap(<String, dynamic>{
        'id': 'evt-null',
        'title': 'Aviso general',
        'description': 'Actividad abierta en el campus.',
        'place_id': null,
        'places': null,
        'start_date': '2026-12-10T16:00:00Z',
        'end_date': null,
        'image_url': null,
        'active': true,
        'created_at': '2026-12-03T12:00:00Z',
      });

      expect(nullableEvent.placeId, isNull);
      expect(nullableEvent.endDate, isNull);
      expect(nullableEvent.imageUrl, isNull);
      expect(nullableEvent.formattedLocation, 'Campus UPIIT');
    });

    test('CampusEvent formatea lugar y planta desde relación places', () {
      final linkedEvent = CampusEvent.fromMap(<String, dynamic>{
        'id': 'evt-lab',
        'title': 'Práctica demostrativa',
        'description': 'Sesión abierta.',
        'place_id': 'place-1',
        'places': <String, dynamic>{
          'id': 'place-1',
          'name': 'Laboratorio de electrónica',
          'zone': 'edificio_principal',
          'building': 'principal',
          'floor': 0,
        },
        'start_date': '2026-12-10T16:00:00Z',
        'end_date': '2026-12-10T18:00:00Z',
        'image_url': '',
        'active': true,
        'created_at': '2026-12-03T12:00:00Z',
      });

      expect(
        linkedEvent.formattedLocation,
        'Laboratorio de electrónica · Planta baja',
      );
      expect(linkedEvent.imageUrl, isNull);
    });
  });

  group('Flujo principal de interfaz, sesión, eventos y tema', () {
    testWidgets(
      'Inicia sesión, navega por Explorar/Eventos/Mapa/Tú, cambia tema y cierra sesión',
      (WidgetTester tester) async {
        SharedPreferences.setMockInitialValues(<String, Object>{});

        final preferences = AppPreferencesController();
        await preferences.load();

        final auth = AuthController();
        await auth.initialize();

        final events = EventsController(preferences: preferences);
        final places = PlacesController();

        await tester.pumpWidget(
          CampusUpiitApp(
            preferencesController: preferences,
            authController: auth,
            eventsController: events,
            placesController: places,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Pantalla de inicio de sesión visible.
        expect(find.text('Iniciar sesión'), findsOneWidget);
        expect(find.text('Crear cuenta'), findsOneWidget);

        // 2. Validación de campos vacíos.
        await tester.tap(find.text('Continuar'));
        await tester.pump();
        expect(find.text('Ingresa tu correo electrónico.'), findsOneWidget);

        // 3. Ingreso con usuario de prueba local.
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'visitante@campus.test');
        await tester.enterText(fields.at(1), 'password123');
        await tester.tap(find.text('Continuar'));
        await tester.pumpAndSettle();

        // 4. Verifica AppShell: AppBar + 3 pestañas ancladas (Explorar, Mapa, Tú).
        expect(find.text('Campus UPIIT'), findsOneWidget);
        expect(find.text('Explorar'), findsOneWidget);
        expect(find.text('Mapa'), findsOneWidget);
        expect(find.text('Tú'), findsOneWidget);
        expect(find.byTooltip('Escanear código QR'), findsOneWidget);
        expect(find.byTooltip('Actividades y avisos'), findsOneWidget);

        // 5. Cambia al filtro de Próximos eventos dentro de Explorar.
        await tester.tap(find.textContaining('Próximos eventos'));
        await tester.pumpAndSettle();
        expect(
          find.text('Recorrido guiado de bienvenida por laboratorios'),
          findsOneWidget,
        );

        // 6. Cambia a la pestaña Mapa.
        await tester.tap(find.text('Mapa'));
        await tester.pumpAndSettle();
        expect(find.text('Planta baja'), findsOneWidget);
        expect(find.text('Planta alta'), findsOneWidget);

        // 7. Cambia a la pestaña Tú y alterna a modo oscuro.
        await tester.tap(find.text('Tú'));
        await tester.pumpAndSettle();
        expect(find.text('Visitante UPIIT'), findsOneWidget);
        expect(find.text('Lugares guardados'), findsOneWidget);
        expect(find.text('Historial de visitas'), findsOneWidget);

        await tester.tap(find.text('Apariencia'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Modo oscuro'));
        await tester.pumpAndSettle();
        expect(preferences.themeMode, ThemeMode.dark);

        // 8. Cierra sesión y vuelve al inicio de sesión.
        await tester.scrollUntilVisible(find.text('Cerrar sesión'), 120);
        await tester.tap(find.text('Cerrar sesión'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Salir'));
        await tester.pumpAndSettle();

        expect(find.text('Iniciar sesión'), findsOneWidget);
      },
    );
  });
}
