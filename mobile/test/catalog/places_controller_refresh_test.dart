// Actualizaciones de lugares en modo conectado simulado (fuente inyectada,
// sin Supabase): errores silenciosos, reintento, favoritos y cierre de sesión.
import 'dart:async';

import 'package:campus_upiit_mobile/features/catalog/data/local_seed_places.dart';
import 'package:campus_upiit_mobile/features/catalog/services/places_controller.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _row(String id, String name) => <String, dynamic>{
  'id': id,
  'name': name,
  'description': 'Descripción de $name',
  'category': 'laboratorio',
  'qr_code': id,
  'active': true,
  'zone': 'edificio_principal',
  'building': 'principal',
  'floor': 0,
  'map_x': 0.5,
  'map_y': 0.5,
  'created_at': '2026-12-01T00:00:00Z',
  'updated_at': '2026-12-01T00:00:00Z',
};

/// Fuente remota simulada: cada consulta toma la siguiente respuesta.
class _FuenteSimulada {
  final List<FutureOr<List<Map<String, dynamic>>> Function()> respuestas =
      <FutureOr<List<Map<String, dynamic>>> Function()>[];
  int consultas = 0;

  void exito(List<Map<String, dynamic>> filas) => respuestas.add(() => filas);
  void fallo() => respuestas.add(() => throw Exception('sin red'));

  Future<List<Map<String, dynamic>>> consultar() async {
    consultas++;
    return await respuestas.removeAt(0)();
  }
}

void main() {
  late _FuenteSimulada fuente;
  late PlacesController controller;
  late int avisos;

  setUp(() {
    fuente = _FuenteSimulada();
    // Con copia local disponible: si se usara como respaldo, las pruebas fallarían.
    controller = PlacesController(localSeed: buildLocalSeedPlaces, placesQuery: fuente.consultar);
    avisos = 0;
    controller.addListener(() => avisos++);
  });

  tearDown(() => controller.dispose());

  test('fallo silencioso con datos: conserva la lista real, registra el error y notifica', () async {
    fuente.exito(<Map<String, dynamic>>[_row('a', 'Aula A'), _row('b', 'Aula B')]);
    await controller.refresh();
    expect(controller.errorMessage, isNull);
    expect(controller.places.map((p) => p.id), <String>['a', 'b']);

    fuente.fallo();
    avisos = 0;
    await controller.refresh(silent: true);
    expect(controller.places.map((p) => p.id), <String>['a', 'b']);
    expect(controller.errorMessage, isNotNull);
    expect(controller.isLoading, isFalse);
    expect(avisos, greaterThan(0));
  });

  test('una actualización exitosa posterior elimina la advertencia (reintento)', () async {
    fuente
      ..exito(<Map<String, dynamic>>[_row('a', 'Aula A')])
      ..fallo()
      ..exito(<Map<String, dynamic>>[_row('a', 'Aula A'), _row('c', 'Aula C')]);
    await controller.refresh();
    await controller.refresh(silent: true);
    expect(controller.errorMessage, isNotNull);
    await controller.refresh(); // Reintentar
    expect(controller.errorMessage, isNull);
    expect(controller.places.map((p) => p.id), <String>['a', 'c']);
    // También una actualización silenciosa exitosa la elimina.
    fuente
      ..fallo()
      ..exito(<Map<String, dynamic>>[_row('a', 'Aula A')]);
    await controller.refresh(silent: true);
    expect(controller.errorMessage, isNotNull);
    await controller.refresh(silent: true);
    expect(controller.errorMessage, isNull);
  });

  test('sin datos previos: estado de error y nunca datos de demostración', () async {
    fuente
      ..fallo()
      ..fallo();
    await controller.refresh(silent: true);
    expect(controller.errorMessage, isNotNull);
    expect(controller.places, isEmpty);
    expect(controller.hasLoaded, isTrue);
    await controller.refresh();
    expect(controller.errorMessage, isNotNull);
    expect(controller.places, isEmpty, reason: 'la copia local no es respaldo en modo conectado');
    expect(fuente.consultas, 2);
  });

  test('los favoritos no ocultan el error de consulta de lugares', () async {
    fuente
      ..exito(<Map<String, dynamic>>[_row('a', 'Aula A')])
      ..fallo();
    await controller.refresh();
    await controller.refresh(silent: true);
    final error = controller.errorMessage;
    expect(error, isNotNull);
    final aula = controller.findById('a')!;
    await controller.toggleFavorite(aula);
    expect(controller.isFavorite('a'), isTrue);
    expect(controller.errorMessage, error);
    await controller.loadFavorites();
    expect(controller.errorMessage, error);
    await controller.toggleFavorite(aula);
    expect(controller.isFavorite('a'), isFalse);
    expect(controller.errorMessage, error);
    expect(controller.places.single.id, 'a');
  });

  test('una consulta iniciada antes de cerrar sesión no restaura datos ni errores', () async {
    final pendienteExito = Completer<List<Map<String, dynamic>>>();
    fuente.respuestas.add(() => pendienteExito.future);
    final carga = controller.refresh();
    expect(controller.isLoading, isTrue);
    await controller.stopAndClear();
    expect(controller.isLoading, isFalse);
    pendienteExito.complete(<Map<String, dynamic>>[_row('vieja', 'Sesión anterior')]);
    await carga;
    expect(controller.places, isEmpty);
    expect(controller.hasLoaded, isFalse);
    expect(controller.errorMessage, isNull);

    // Igual con una consulta que falla después del cierre.
    final pendienteFallo = Completer<List<Map<String, dynamic>>>();
    fuente.respuestas.add(() => pendienteFallo.future);
    final carga2 = controller.refresh(silent: true);
    await controller.stopAndClear();
    pendienteFallo.completeError(Exception('sin red'));
    await carga2;
    expect(controller.errorMessage, isNull);
    expect(controller.hasLoaded, isFalse);

    // La sesión nueva carga con normalidad.
    fuente.exito(<Map<String, dynamic>>[_row('nueva', 'Sesión nueva')]);
    await controller.refresh();
    expect(controller.places.single.id, 'nueva');
  });

  test('modo demostración: una carga pendiente al cerrar sesión no restaura la lista', () async {
    final demo = PlacesController(localSeed: buildLocalSeedPlaces);
    final carga = demo.refresh();
    await demo.stopAndClear();
    await carga;
    expect(demo.places, isEmpty);
    expect(demo.hasLoaded, isFalse);
    await demo.refresh();
    expect(demo.places.length, 21);
    demo.dispose();
  });
}
