import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/config/supabase_initializer.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/pages/auth_gate.dart';
import 'features/auth/services/auth_controller.dart';
import 'features/catalog/services/places_controller.dart';
import 'features/events/services/events_controller.dart';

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

  final placesController = PlacesController();

  runApp(
    CampusUpiitApp(
      preferencesController: preferencesController,
      authController: authController,
      eventsController: eventsController,
      placesController: placesController,
    ),
  );
}

class CampusUpiitApp extends StatelessWidget {
  const CampusUpiitApp({
    super.key,
    required this.preferencesController,
    required this.authController,
    required this.eventsController,
    required this.placesController,
  });

  final AppPreferencesController preferencesController;
  final AuthController authController;
  final EventsController eventsController;
  final PlacesController placesController;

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
          ),
        );
      },
    );
  }
}
