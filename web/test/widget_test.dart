import 'dart:typed_data';

import 'package:campus_upiit_web/core/theme/theme_controller.dart';
import 'package:campus_upiit_web/core/utils/validators.dart';
import 'package:campus_upiit_web/features/auth/services/admin_auth_controller.dart';
import 'package:campus_upiit_web/features/events/models/campus_event.dart';
import 'package:campus_upiit_web/features/events/services/events_controller.dart';
import 'package:campus_upiit_web/features/places/models/campus_place.dart';
import 'package:campus_upiit_web/features/places/services/places_controller.dart';
import 'package:campus_upiit_web/features/stats/services/stats_controller.dart';
import 'package:campus_upiit_web/features/users/services/users_controller.dart';
import 'package:campus_upiit_web/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Validaciones de seguridad y archivos binarios', () {
    test('Valida contraseñas robustas y correos', () {
      expect(CampusValidators.validateEmail('admin@campus.test'), isNull);
      expect(CampusValidators.validateEmail('invalido'), isNotNull);

      expect(CampusValidators.validateStrongPassword('12345'), isNotNull);
      expect(CampusValidators.validateStrongPassword('abcdefgh'), isNotNull);
      expect(CampusValidators.validateStrongPassword('Admin123'), isNull);
    });

    test('Valida slugs QR y cabeceras binarias de .glb e imágenes', () {
      expect(CampusValidators.validateQrCode('lab-computo-1'), isNull);
      expect(CampusValidators.validateQrCode('Lab 1!'), isNotNull);

      final validGlb = Uint8List.fromList(<int>[
        0x67, 0x6C, 0x54, 0x46, // glTF
        0x02, 0x00, 0x00, 0x00,
        0x0C, 0x00, 0x00, 0x00,
      ]);
      expect(
        CampusValidators.validateGlbFile(
          fileName: 'modelo.glb',
          bytes: validGlb,
        ),
        isNull,
      );

      final fakeGlb = Uint8List.fromList(<int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
      expect(
        CampusValidators.validateGlbFile(
          fileName: 'falso.glb',
          bytes: fakeGlb,
        ),
        isNotNull,
      );
    });

    test('Modelos CampusPlace y CampusEvent soportan campos opcionales NULL', () {
      final place = CampusPlace.fromMap(<String, dynamic>{
        'id': 'p-1',
        'name': 'Lobby',
        'description': 'Recepción principal.',
        'category': 'area_comun',
        'qr_code': 'lobby',
        'active': true,
        'image_url': null,
        'model_url': null,
        'zone': 'edificio_principal',
        'floor': 0,
        'created_at': '2026-12-03T10:00:00Z',
        'updated_at': '2026-12-03T10:00:00Z',
      });
      expect(place.hasImage, isFalse);
      expect(place.hasModel, isFalse);
      expect(place.formattedLocation, 'Edificio principal · Planta baja');

      final event = CampusEvent.fromMap(<String, dynamic>{
        'id': 'e-1',
        'title': 'Evento general',
        'description': 'Descripción.',
        'start_date': '2026-12-10T10:00:00Z',
        'end_date': null,
        'place_id': null,
        'places': null,
        'active': true,
        'created_at': '2026-12-03T10:00:00Z',
      });
      expect(event.placeId, isNull);
      expect(event.endDate, isNull);
    });
  });

  group('Flujo administrativo responsivo y control de acceso', () {
    testWidgets(
      'Rechaza visitante, permite acceso admin y navega por secciones',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        SharedPreferences.setMockInitialValues(<String, Object>{});
        final prefs = AppPreferencesController();
        await prefs.load();

        final auth = AdminAuthController();
        await auth.initialize();

        await tester.pumpWidget(
          CampusUpiitAdminWebApp(
            preferencesController: prefs,
            authController: auth,
            placesController: PlacesController(),
            eventsController: EventsController(),
            usersController: UsersController(),
            statsController: StatsController(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Acceso administrativo'), findsOneWidget);

        // 1. Intento de ingreso con cuenta visitante -> debe denegarse.
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'visitante@campus.test');
        await tester.enterText(fields.at(1), 'Visitante123!');
        await tester.tap(find.text('Iniciar sesión'));
        await tester.pumpAndSettle();
        expect(find.textContaining('exclusivo para administradores'), findsOneWidget);

        // 2. Ingreso con cuenta administrativa.
        await tester.enterText(fields.at(0), 'admin@campus.test');
        await tester.enterText(fields.at(1), 'Admin123!');
        await tester.ensureVisible(find.text('Iniciar sesión'));
        await tester.tap(find.text('Iniciar sesión'));
        await tester.pumpAndSettle();

        expect(find.text('Lugares'), findsWidgets);
        expect(find.text('Eventos'), findsWidgets);
        expect(find.text('Usuarios'), findsWidgets);
        expect(find.text('Estadísticas'), findsWidgets);
        expect(find.text('Seguridad'), findsWidgets);

        // 3. Navegar a Lugares y verificar los 21 lugares semilla.
        await tester.tap(find.text('Lugares').first);
        await tester.pumpAndSettle();
        expect(find.textContaining('21 lugares registrados'), findsOneWidget);
      },
    );
  });
}
