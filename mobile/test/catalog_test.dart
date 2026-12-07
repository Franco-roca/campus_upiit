import 'package:campus_upiit_mobile/core/theme/app_theme.dart';
import 'package:campus_upiit_mobile/features/catalog/data/local_seed_places.dart';
import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/catalog/models/place_filter.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/place_detail_page.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/places_catalog_slot.dart';
import 'package:campus_upiit_mobile/features/catalog/pages/saved_places_page.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _row({
  String id = 'p-1',
  String name = 'Laboratorio de química',
  Object? zone = 'edificio_principal',
  Object? floor = 0,
  Object? imageUrl,
  Object? modelUrl,
}) {
  return <String, dynamic>{
    'id': id,
    'name': name,
    'description': 'Espacio destinado a prácticas de química.',
    'category': 'laboratorio',
    'image_url': imageUrl,
    'model_url': modelUrl,
    'latitude': null,
    'longitude': null,
    'map_x': null,
    'map_y': null,
    'qr_code': 'lab-quimica',
    'active': true,
    'created_by': null,
    'created_at': '2026-11-30T10:00:00Z',
    'updated_at': '2026-11-30T10:00:00Z',
    'zone': zone,
    'building': 'principal',
    'floor': floor,
  };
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
  group('Modelo Place', () {
    test('convierte una fila completa de public.places', () {
      final place = Place.fromMap(
        _row(
          imageUrl: 'https://example.com/foto.jpg',
          modelUrl: 'https://example.com/modelo.glb',
        ),
      );

      expect(place.id, 'p-1');
      expect(place.qrCode, 'lab-quimica');
      expect(place.hasImage, isTrue);
      expect(place.hasModel, isTrue);
      expect(place.zoneLabel, 'Edificio principal');
      expect(place.floorLabel, 'Planta baja');
      expect(place.categoryLabel, 'Laboratorios');
      expect(place.buildingLabel, 'Edificio principal');
      expect(place.shortLocation, 'Edificio principal · Planta baja');
    });

    test('tolera campos opcionales en null o vacíos', () {
      final place = Place.fromMap(
        _row(zone: null, floor: null, imageUrl: '  '),
      );

      expect(place.imageUrl, isNull);
      expect(place.modelUrl, isNull);
      expect(place.mapX, isNull);
      expect(place.zone, isNull);
      expect(place.floor, isNull);
      expect(place.floorLabel, 'Sin nivel asignado');
      expect(place.zoneLabel, 'Campus UPIIT');
      expect(place.shortLocation, 'Campus UPIIT');
    });

    test('convierte números que llegan como texto o entero', () {
      final map = _row()
        ..['map_x'] = 1
        ..['map_y'] = '0.25'
        ..['floor'] = 1.0;
      final place = Place.fromMap(map);
      expect(place.mapX, 1.0);
      expect(place.mapY, 0.25);
      expect(place.floor, 1);
    });

    test('la copia local tiene los 21 lugares de seed.sql con QR únicos', () {
      final seed = buildLocalSeedPlaces();
      expect(seed, hasLength(21));
      expect(seed.map((p) => p.qrCode).toSet(), hasLength(21));
      expect(seed.where((p) => p.floor == 1), hasLength(6));
    });
  });

  group('Filtros del catálogo', () {
    final seed = buildLocalSeedPlaces();

    test('sin filtros devuelve todo', () {
      expect(PlaceFilter.none.apply(seed), hasLength(21));
    });

    test('la búsqueda ignora mayúsculas y acentos', () {
      final result = const PlaceFilter(query: 'QUIMICA').apply(seed);
      expect(result.map((p) => p.name), <String>['Laboratorio de química']);
    });

    test('busca también en la descripción', () {
      final result = const PlaceFilter(query: 'docente').apply(seed);
      expect(result.single.name, 'Sala de maestros');
    });

    test('combina zona, planta y categoría', () {
      final labsPlantaAlta = const PlaceFilter(
        zone: 'edificio_principal',
        floor: 1,
        category: 'laboratorio',
      ).apply(seed);
      expect(labsPlantaAlta, hasLength(3));
      expect(labsPlantaAlta.every((p) => p.name.contains('cómputo')), isTrue);

      final exterior = const PlaceFilter(zone: 'exterior').apply(seed);
      expect(exterior, hasLength(3));

      final sanitarios = const PlaceFilter(category: 'sanitarios').apply(seed);
      expect(sanitarios, hasLength(3));
    });

    test('copyWith permite quitar un filtro con null', () {
      const base = PlaceFilter(zone: 'exterior', floor: 0);
      final cleared = base.copyWith(zone: () => null);
      expect(cleared.zone, isNull);
      expect(cleared.floor, 0);
      expect(base.clearSelections().hasSelections, isFalse);
    });
  });

  group('PlacesController sin conexión (modo local)', () {
    test('carga el catálogo ordenado y aplica filtros', () async {
      final controller = PlacesController();
      await controller.startForAuthenticatedSession();

      expect(controller.places, hasLength(21));
      expect(controller.places.first.name, 'Baños de planta alta');

      controller.setZone('patio_maniobras');
      expect(controller.visiblePlaces, hasLength(5));
      controller.setQuery('fondo');
      expect(controller.visiblePlaces.single.name, 'Salones de fondo');
      controller.resetFilter();
      expect(controller.visiblePlaces, hasLength(21));
    });

    test(
      'agrega, ordena y quita favoritos; se limpian al cerrar sesión',
      () async {
        final controller = PlacesController();
        await controller.startForAuthenticatedSession();
        final lobby = controller.places.firstWhere((p) => p.name == 'Lobby');
        final lab = controller.places.firstWhere(
          (p) => p.qrCode == 'lab-fisica',
        );

        await controller.toggleFavorite(lobby);
        await controller.toggleFavorite(lab);
        expect(controller.isFavorite(lobby.id), isTrue);
        expect(controller.favoritePlaces.map((p) => p.id), <String>[
          lab.id,
          lobby.id,
        ]);

        await controller.toggleFavorite(lobby);
        expect(controller.isFavorite(lobby.id), isFalse);
        expect(controller.favoritePlaces, hasLength(1));

        await controller.stopAndClear();
        expect(controller.favoritePlaces, isEmpty);
        expect(controller.places, isEmpty);
      },
    );

    test('busca un lugar por su código QR', () async {
      final controller = PlacesController();
      await controller.refresh();
      expect(
        controller.findByQrCode('lab-computo-2')?.name,
        'Laboratorio de cómputo 2',
      );
      expect(controller.findByQrCode('no-existe'), isNull);
    });
  });

  group('Pantallas del catálogo', () {
    testWidgets('lista, filtra, guarda y abre el detalle', (tester) async {
      _phoneSize(tester);
      final controller = PlacesController();
      await tester.runAsync(controller.refresh);

      await tester.pumpWidget(
        _host(Scaffold(body: PlacesCatalogSlot(controller: controller))),
      );
      await tester.pumpAndSettle();

      expect(find.text('21 lugares'), findsOneWidget);

      // Búsqueda sin resultados y restablecer.
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('Sin resultados'), findsOneWidget);
      await tester.tap(find.text('Ver todos'));
      await tester.pumpAndSettle();
      expect(find.text('21 lugares'), findsOneWidget);

      // Filtro por planta alta desde la hoja inferior.
      await tester.tap(find.text('Planta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Planta alta').last);
      await tester.pumpAndSettle();
      expect(find.text('6 lugares'), findsOneWidget);
      expect(find.text('Limpiar'), findsOneWidget);

      // Guardar desde la tarjeta.
      final firstSave = find.byTooltip('Guardar lugar').first;
      await tester.tap(firstSave);
      await tester.pumpAndSettle();
      expect(controller.favoritePlaces, hasLength(1));
      expect(find.byTooltip('Quitar de guardados'), findsOneWidget);

      // Abrir detalle.
      await tester.scrollUntilVisible(
        find.text('Ventanillas'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(RefreshIndicator),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('Ventanillas'));
      await tester.pumpAndSettle();
      expect(find.byType(PlaceDetailPage), findsOneWidget);
      expect(find.text('Acerca de este lugar'), findsOneWidget);
      expect(find.text('Nivel'), findsOneWidget);
      expect(find.text('Ver en 3D'), findsNothing);
    });

    testWidgets(
      'el botón 3D aparece solo con model_url y usa el punto de extensión',
      (tester) async {
        final place = Place.fromMap(
          _row(modelUrl: 'https://example.com/m.glb'),
        );
        _phoneSize(tester);
        final controller = PlacesController(localSeed: () => <Place>[place]);
        await tester.runAsync(controller.refresh);

        Place? opened;
        PlaceDetailPage.modelViewerLauncher = (context, p) async => opened = p;
        addTearDown(() => PlaceDetailPage.modelViewerLauncher = null);

        await tester.pumpWidget(
          _host(PlaceDetailPage(controller: controller, initialPlace: place)),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.text('Ver en 3D'));
        await tester.tap(find.text('Ver en 3D'));
        await tester.pumpAndSettle();
        expect(opened?.id, place.id);

        await tester.tap(find.text('Guardar lugar'));
        await tester.pumpAndSettle();
        expect(find.text('Guardado'), findsOneWidget);
        expect(controller.isFavorite(place.id), isTrue);
      },
    );

    testWidgets(
      'Lugares guardados muestra vacío y luego la lista sincronizada',
      (tester) async {
        final controller = PlacesController();
        await tester.runAsync(controller.refresh);

        await tester.pumpWidget(_host(SavedPlacesPage(controller: controller)));
        await tester.pumpAndSettle();
        expect(find.text('Aún no has guardado lugares'), findsOneWidget);

        final lobby = controller.places.firstWhere((p) => p.name == 'Lobby');
        await tester.runAsync(() => controller.toggleFavorite(lobby));
        await tester.pumpAndSettle();
        expect(find.text('Lobby'), findsOneWidget);

        await tester.tap(find.byTooltip('Quitar de guardados'));
        await tester.pumpAndSettle();
        expect(find.text('Aún no has guardado lugares'), findsOneWidget);
      },
    );
  });
}
