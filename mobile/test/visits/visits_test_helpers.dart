import 'package:campus_upiit_mobile/features/catalog/models/place.dart';
import 'package:campus_upiit_mobile/features/visits/data/demo_visit_repository.dart';

Place lugar(String id, {bool active = true}) => Place(
  id: id,
  name: 'Lugar $id',
  description: '',
  category: 'laboratorio',
  qrCode: id,
  active: active,
  createdAt: DateTime.utc(2026, 12, 1),
  updatedAt: DateTime.utc(2026, 12, 1),
);

/// Catálogo, sesión y reloj simulados alrededor de un [DemoVisitRepository].
class EntornoDemo {
  EntornoDemo() {
    repo = DemoVisitRepository(
      currentUserId: () => usuario,
      findPlace: (id) => catalogo[id],
      clock: () => ahora,
    );
  }

  late final DemoVisitRepository repo;
  String? usuario = 'usuario-a';
  DateTime ahora = DateTime.utc(2026, 12, 7, 15);
  final Map<String, Place> catalogo = <String, Place>{
    'lab': lugar('lab'),
    'aula': lugar('aula'),
    'cerrado': lugar('cerrado', active: false),
  };

  void avanzar(Duration d) => ahora = ahora.add(d);
}
