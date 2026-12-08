// GENERADO por scripts/generar-svg-flutter.mjs. NO EDITAR A MANO: regenerar.
// Fuentes: maps/data/places.json (vistas y viewBox congelados) y
// maps/data/map_coordinates.json (coordenadas definitivas v1).
// Destino previsto: mobile/lib/features/map/data/campus_map_views.dart (Sprint 3).
// PENDIENTE: la compatibilidad definitiva de este código y de los SVG derivados
// requiere una prueba real en Flutter (flutter analyze, flutter test y render en dispositivo).

/// viewBox congelado de un plano, en unidades del SVG.
class CampusMapViewBox {
  const CampusMapViewBox(this.x, this.y, this.width, this.height);

  final double x;
  final double y;
  final double width;
  final double height;

  double get aspectRatio => width / height;
}

/// Zona táctil del mapa general que abre otra vista (solo navegación).
class CampusMapHotspot {
  const CampusMapHotspot({
    required this.targetViewId,
    required this.label,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  final String targetViewId;
  final String? label;
  final double left;
  final double top;
  final double width;
  final double height;

  /// [x] e [y] en unidades del viewBox.
  bool contains(double x, double y) =>
      x >= left && x <= left + width && y >= top && y <= top + height;
}

/// Una de las cinco vistas del mapa móvil.
class CampusMapView {
  const CampusMapView({
    required this.id,
    required this.title,
    required this.asset,
    required this.viewBox,
    required this.navigationOnly,
    required this.zone,
    required this.floor,
    required this.coordinatesVersion,
    required this.expectedPlaces,
    required this.hotspots,
  });

  final String id;
  final String title;
  final String asset;
  final CampusMapViewBox viewBox;
  final bool navigationOnly;
  final String? zone;
  final int? floor;
  final int? coordinatesVersion;
  final int expectedPlaces;
  final List<CampusMapHotspot> hotspots;

  /// Un lugar se dibuja en esta vista si coinciden zone y floor (nunca en el mapa general).
  bool showsPlace(String? placeZone, int? placeFloor) =>
      !navigationOnly && placeZone == zone && placeFloor == floor;
}

class CampusMapViews {
  CampusMapViews._();

  static const String generalId = 'campus_general';

  static const List<CampusMapView> all = <CampusMapView>[
    CampusMapView(
      id: 'campus_general',
      title: 'Mapa general',
      asset: 'assets/maps/campus_general.svg',
      viewBox: CampusMapViewBox(0.0, 0.0, 920.0, 630.0),
      navigationOnly: true,
      zone: null,
      floor: null,
      coordinatesVersion: null,
      expectedPlaces: 0,
      hotspots: <CampusMapHotspot>[
        CampusMapHotspot(targetViewId: 'planta_alta', label: 'Abrir plano: Planta alta', left: 419.5, top: 195.0, width: 115.0, height: 40.0),
        CampusMapHotspot(targetViewId: 'planta_baja', label: 'Abrir plano: Planta baja', left: 419.5, top: 250.0, width: 115.0, height: 40.0),
        CampusMapHotspot(targetViewId: 'patio_maniobras', label: 'Abrir plano: Patio de maniobras', left: 40.0, top: 60.0, width: 507.0, height: 90.0),
        CampusMapHotspot(targetViewId: 'exterior', label: 'Abrir plano: Zona exterior', left: 304.0, top: 306.0, width: 530.0, height: 185.0),
      ],
    ),
    CampusMapView(
      id: 'planta_baja',
      title: 'Planta baja',
      asset: 'assets/maps/planta_baja.svg',
      viewBox: CampusMapViewBox(0.0, 0.0, 640.0, 740.0),
      navigationOnly: false,
      zone: 'edificio_principal',
      floor: 0,
      coordinatesVersion: 1,
      expectedPlaces: 7,
      hotspots: <CampusMapHotspot>[],
    ),
    CampusMapView(
      id: 'planta_alta',
      title: 'Planta alta',
      asset: 'assets/maps/planta_alta.svg',
      viewBox: CampusMapViewBox(0.0, 0.0, 640.0, 780.0),
      navigationOnly: false,
      zone: 'edificio_principal',
      floor: 1,
      coordinatesVersion: 1,
      expectedPlaces: 6,
      hotspots: <CampusMapHotspot>[],
    ),
    CampusMapView(
      id: 'exterior',
      title: 'Zona exterior',
      asset: 'assets/maps/exterior.svg',
      viewBox: CampusMapViewBox(0.0, 0.0, 1000.0, 560.0),
      navigationOnly: false,
      zone: 'exterior',
      floor: null,
      coordinatesVersion: 1,
      expectedPlaces: 3,
      hotspots: <CampusMapHotspot>[],
    ),
    CampusMapView(
      id: 'patio_maniobras',
      title: 'Patio de maniobras',
      asset: 'assets/maps/patio_maniobras.svg',
      viewBox: CampusMapViewBox(0.0, 0.0, 1000.0, 320.0),
      navigationOnly: false,
      zone: 'patio_maniobras',
      floor: null,
      coordinatesVersion: 1,
      expectedPlaces: 5,
      hotspots: <CampusMapHotspot>[],
    ),
  ];

  static CampusMapView? byId(String id) {
    for (final view in all) {
      if (view.id == id) return view;
    }
    return null;
  }

  /// Vista donde se ubica un lugar según su zone y floor, o null si no tiene plano.
  static CampusMapView? forPlace(String? zone, int? floor) {
    for (final view in all) {
      if (view.showsPlace(zone, floor)) return view;
    }
    return null;
  }

  /// Coordenadas definitivas v1 EXCLUSIVAMENTE para el modo demostración
  /// (SupabaseInitializer.isReady == false) y las pruebas.
  /// Con Supabase configurado los marcadores se leen de places.map_x / map_y; si la
  /// consulta falla se muestra el error y se ofrece reintentar: nunca usar estos
  /// datos en silencio como sustituto.
  static const Map<String, List<double>> fallbackCoordinates = <String, List<double>>{
    'entrada-edificio': <double>[0.635478, 0.926296],
    'lobby': <double>[0.429451, 0.853942],
    'lab-electronica': <double>[0.574295, 0.661717],
    'lab-fisica': <double>[0.574295, 0.526728],
    'lab-quimica': <double>[0.700408, 0.470572],
    'lab-biologia': <double>[0.704154, 0.640119],
    'banos-pb': <double>[0.701657, 0.293466],
    'ventanillas': <double>[0.498026, 0.579644],
    'lab-computo-1': <double>[0.576994, 0.336663],
    'lab-computo-2': <double>[0.573046, 0.223272],
    'lab-computo-3': <double>[0.174254, 0.195194],
    'sala-maestros': <double>[0.174254, 0.37122],
    'banos-pa': <double>[0.700712, 0.342063],
    'estacionamiento': <double>[0.716505, 0.700821],
    'entrada-principal': <double>[0.4, 0.594487],
    'patio-principal': <double>[0.484142, 0.410714],
    'banos-patio-maniobras': <double>[0.923625, 0.495449],
    'patio-maniobras': <double>[0.801942, 0.30532],
    'pasillo': <double>[0.660194, 0.612763],
    'salones': <double>[0.566343, 0.337682],
    'salones-fondo': <double>[0.256958, 0.329591],
  };
}
