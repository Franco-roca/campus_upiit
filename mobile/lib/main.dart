import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_initializer.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/pages/auth_gate.dart';
import 'features/auth/services/auth_controller.dart';
import 'features/catalog/pages/place_detail_page.dart';
import 'features/catalog/services/places_controller.dart';
import 'features/events/services/events_controller.dart';
import 'features/map/data/map_demo_coordinates.dart';
import 'features/map/data/place_map_extension.dart';
import 'features/map/pages/campus_map_focus_page.dart';
import 'features/visits/data/demo_visit_repository.dart';
import 'features/visits/data/supabase_visit_repository.dart';
import 'features/visits/services/visits_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SupabaseInitializer.ensureInitialized();

  final preferencesController = AppPreferencesController();
  await preferencesController.load();

  final authController = AuthController();
  await authController.initialize();

  final eventsController = EventsController(
    preferences: preferencesController,
  );

  // Sprint 3: el catálogo local (solo modo demostración) incluye las
  // coordenadas definitivas del mapa, asociadas por qr_code.
  final placesController = PlacesController(
    localSeed: buildDemoPlacesWithMapCoordinates,
  );
  final visitsController = buildVisitsController(
    client: SupabaseInitializer.isReady ? SupabaseInitializer.client : null,
    auth: authController,
    places: placesController,
  );
  // Sprint 3: acción "Ver en el mapa" de la ficha compartida.
  PlaceDetailPage.mapLauncher = CampusMapFocusPage.open;
  PlaceDetailPage.canShowOnMap = (place) => place.canShowOnMap;

  runApp(
    CampusUpiitApp(
      preferencesController: preferencesController,
      authController: authController,
      eventsController: eventsController,
      placesController: placesController,
      visitsController: visitsController,
    ),
  );
}

/// Única instancia de visitas de la app: Supabase en modo conectado ([client])
/// y memoria en modo demostración. Nunca se recurre a la demostración ante un
/// error de Supabase: el error se muestra y no se simulan registros.
VisitsController buildVisitsController({
  required SupabaseClient? client,
  required AuthController auth,
  required PlacesController places,
}) {
  String? currentUserId() => auth.profile?.id;
  return VisitsController(
    repository: client != null
        ? SupabaseVisitRepository(
            client: client,
            currentUserId: currentUserId,
            findPlace: places.findById,
          )
        : DemoVisitRepository(
            currentUserId: currentUserId,
            findPlace: places.findById,
          ),
    pageSize: 50,
  );
}

class CampusUpiitApp extends StatelessWidget {
  const CampusUpiitApp({
    super.key,
    required this.preferencesController,
    required this.authController,
    required this.eventsController,
    required this.placesController,
    this.visitsController,
  });

  final AppPreferencesController preferencesController;
  final AuthController authController;
  final EventsController eventsController;
  final PlacesController placesController;
  final VisitsController? visitsController;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: preferencesController,
      builder: (context, _) {
        return MaterialApp(
          title: 'Campus UPIIT',
          debugShowCheckedModeBanner: false,
          themeMode: preferencesController.themeMode,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          builder: (context, child) {
            final brightness = Theme.of(context).brightness;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: AppTheme.overlayStyleFor(brightness),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: AuthGate(
            authController: authController,
            preferencesController: preferencesController,
            eventsController: eventsController,
            placesController: placesController,
            visitsController: visitsController,
          ),
        );
      },
    );
  }
}
