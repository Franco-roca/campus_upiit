import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/place_detail_page.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:campus_upiit_mobile/features/catalog/services/webar_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Place _place({
  String id = 'p-lab-1',
  String name = 'Laboratorio de cómputo 1',
  String qrCode = 'lab-computo-1',
  String? modelUrl =
      'https://abc.supabase.co/storage/v1/object/public/place-models/campus/computadora.glb',
}) {
  return Place.fromMap(<String, dynamic>{
    'id': id,
    'name': name,
    'description': 'Espacio destinado a prácticas de cómputo.',
    'category': 'laboratorio',
    'image_url': null,
    'model_url': modelUrl,
    'latitude': null,
    'longitude': null,
    'map_x': null,
    'map_y': null,
    'qr_code': qrCode,
    'active': true,
    'created_by': null,
    'created_at': '2026-11-30T10:00:00Z',
    'updated_at': '2026-11-30T10:00:00Z',
    'zone': 'edificio_principal',
    'building': 'principal',
    'floor': 1,
  });
}

void _phoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

Widget _host(Widget child) {
  return MaterialApp(theme: AppTheme.light, home: child);
}

void main() {
  tearDown(() {
    WebArLauncher.testBaseUrlOverride = null;
    WebArLauncher.testUrlOpener = null;
    PlaceDetailPage.modelViewerLauncher = null;
  });

  group('WebArLauncher — construcción de enlaces y validación', () {
    test('construye el enlace WebAR en producción usando place.qrCode', () {
      final result = WebArLauncher.resolvePlaceUri(
        _place(),
        baseUrlOverride: 'https://campus-upiit-ar.vercel.app',
      );

      expect(result.isSuccess, isTrue);
      expect(
        result.uri.toString(),
        'https://campus-upiit-ar.vercel.app/?qr=lab-computo-1',
      );
      expect(result.uri!.queryParameters, <String, String>{
        'qr': 'lab-computo-1',
      });
    });

    test('construye el enlace WebAR en desarrollo local loopback', () {
      final result = WebArLauncher.resolvePlaceUri(
        _place(qrCode: 'lab-biologia'),
        baseUrlOverride: 'http://localhost:5173',
      );

      expect(result.isSuccess, isTrue);
      expect(result.uri.toString(), 'http://localhost:5173/?qr=lab-biologia');
    });

    test('no transmite credenciales ni tokens en la URL generada', () {
      final result = WebArLauncher.resolvePlaceUri(
        _place(),
        baseUrlOverride: 'https://campus-upiit-ar.vercel.app/',
      );

      expect(result.isSuccess, isTrue);
      final uri = result.uri!;
      expect(uri.userInfo, isEmpty);
      expect(uri.fragment, isEmpty);
      expect(uri.queryParameters.keys, <String>['qr']);
      expect(uri.queryParameters.containsKey('token'), isFalse);
      expect(uri.queryParameters.containsKey('access_token'), isFalse);
      expect(uri.queryParameters.containsKey('refresh_token'), isFalse);
      expect(uri.queryParameters.containsKey('password'), isFalse);
    });

    test('rechaza instalaciones sin modelo 3D', () {
      final result = WebArLauncher.resolvePlaceUri(
        _place(modelUrl: null),
        baseUrlOverride: 'https://campus-upiit-ar.vercel.app',
      );

      expect(result.isSuccess, isFalse);
      expect(result.status, WebArLaunchStatus.noModel);
      expect(result.message, contains('modelo 3D'));
    });

    test('rechaza qrCode vacío o mayor a 128 caracteres', () {
      final emptyQr = WebArLauncher.resolvePlaceUri(
        _place(qrCode: '   '),
        baseUrlOverride: 'https://campus-upiit-ar.vercel.app',
      );
      expect(emptyQr.status, WebArLaunchStatus.invalidQrCode);

      final longQr = WebArLauncher.resolvePlaceUri(
        _place(qrCode: 'a' * 129),
        baseUrlOverride: 'https://campus-upiit-ar.vercel.app',
      );
      expect(longQr.status, WebArLaunchStatus.invalidQrCode);
    });

    test('rechaza configuración faltante o insegura', () {
      final unconfigured = WebArLauncher.resolvePlaceUri(
        _place(),
        baseUrlOverride: '',
      );
      expect(unconfigured.status, WebArLaunchStatus.notConfigured);

      final placeholder = WebArLauncher.resolvePlaceUri(
        _place(),
        baseUrlOverride: 'https://TU_WEBAR.example.com',
      );
      expect(placeholder.status, WebArLaunchStatus.notConfigured);

      final nonLoopbackHttp = WebArLauncher.resolvePlaceUri(
        _place(),
        baseUrlOverride: 'http://192.168.1.50:5173',
      );
      expect(nonLoopbackHttp.status, WebArLaunchStatus.invalidBaseUrl);
    });

    test('gestiona errores cuando el navegador no puede abrir el enlace',
        () async {
      final returnedFalse = await WebArLauncher.openPlace(
        _place(),
        baseUrlOverride: 'https://campus-upiit-ar.vercel.app',
        urlOpener: (_) async => false,
      );
      expect(returnedFalse.status, WebArLaunchStatus.launchFailed);
      expect(returnedFalse.message, isNotNull);

      final threwError = await WebArLauncher.openPlace(
        _place(),
        baseUrlOverride: 'https://campus-upiit-ar.vercel.app',
        urlOpener: (_) async => throw Exception('sin navegador'),
      );
      expect(threwError.status, WebArLaunchStatus.launchFailed);
      expect(threwError.message, isNotNull);
    });
  });

  group('PlaceDetailPage — integración Ver en 3D y compatibilidad', () {
    testWidgets(
      'abre WebAR con el qrCode real y conserva el estado de sesión del catálogo',
      (tester) async {
        _phoneSize(tester);
        final place = _place();
        final controller = PlacesController(localSeed: () => <Place>[place]);
        await tester.runAsync(controller.startForAuthenticatedSession);
        await tester.runAsync(() => controller.toggleFavorite(place));

        Uri? launchedUri;
        WebArLauncher.testBaseUrlOverride = 'https://campus-upiit-ar.vercel.app';
        WebArLauncher.testUrlOpener = (uri) async {
          launchedUri = uri;
          return true;
        };

        await tester.pumpWidget(
          _host(PlaceDetailPage(controller: controller, initialPlace: place)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ver en 3D'), findsOneWidget);
        expect(
          find.byKey(const ValueKey<String>('place-detail-no-model-notice')),
          findsNothing,
        );

        await tester.ensureVisible(find.text('Ver en 3D'));
        await tester.tap(find.text('Ver en 3D'));
        await tester.pumpAndSettle();

        expect(
          launchedUri.toString(),
          'https://campus-upiit-ar.vercel.app/?qr=lab-computo-1',
        );
        // La sesión del catálogo y favoritos permanece intacta tras abrir WebAR.
        expect(controller.places, hasLength(1));
        expect(controller.isFavorite(place.id), isTrue);
      },
    );

    testWidgets(
      'informa claramente cuando la instalación no dispone de modelo 3D',
      (tester) async {
        _phoneSize(tester);
        final placeWithoutModel = _place(
          id: 'p-ventanillas',
          name: 'Ventanillas',
          qrCode: 'ventanillas',
          modelUrl: null,
        );
        final controller = PlacesController(
          localSeed: () => <Place>[placeWithoutModel],
        );
        await tester.runAsync(controller.refresh);

        await tester.pumpWidget(
          _host(
            PlaceDetailPage(
              controller: controller,
              initialPlace: placeWithoutModel,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ver en 3D'), findsNothing);
        expect(
          find.byKey(const ValueKey<String>('place-detail-no-model-notice')),
          findsOneWidget,
        );
        expect(
          find.text('Esta instalación aún no cuenta con modelo 3D disponible.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'muestra un aviso claro si WebAR no está configurado o falla la navegación',
      (tester) async {
        _phoneSize(tester);
        final place = _place();
        final controller = PlacesController(localSeed: () => <Place>[place]);
        await tester.runAsync(controller.refresh);

        WebArLauncher.testBaseUrlOverride = '';

        await tester.pumpWidget(
          _host(PlaceDetailPage(controller: controller, initialPlace: place)),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Ver en 3D'));
        await tester.tap(find.text('Ver en 3D'));
        await tester.pumpAndSettle();

        expect(
          find.text('El módulo WebAR no está configurado en este entorno.'),
          findsOneWidget,
        );

        // Ahora con URL válida pero fallo del navegador.
        WebArLauncher.testBaseUrlOverride = 'https://campus-upiit-ar.vercel.app';
        WebArLauncher.testUrlOpener = (_) async => false;

        await tester.tap(find.text('Ver en 3D'));
        await tester.pumpAndSettle();

        expect(
          find.textContaining('No se pudo abrir el visor 3D/AR'),
          findsOneWidget,
        );
      },
    );
  });
}
