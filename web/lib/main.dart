import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/config/supabase_initializer.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/pages/auth_gate.dart';
import 'features/auth/services/admin_auth_controller.dart';
import 'features/events/services/events_controller.dart';
import 'features/places/services/places_controller.dart';
import 'features/stats/services/stats_controller.dart';
import 'features/users/services/users_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_MX', null);
  await SupabaseInitializer.ensureInitialized();

  final preferencesController = AppPreferencesController();
  await preferencesController.load();

  final authController = AdminAuthController();
  await authController.initialize();

  runApp(
    CampusUpiitAdminWebApp(
      preferencesController: preferencesController,
      authController: authController,
      placesController: PlacesController(),
      eventsController: EventsController(),
      usersController: UsersController(),
      statsController: StatsController(),
    ),
  );
}

class CampusUpiitAdminWebApp extends StatelessWidget {
  const CampusUpiitAdminWebApp({
    super.key,
    required this.preferencesController,
    required this.authController,
    required this.placesController,
    required this.eventsController,
    required this.usersController,
    required this.statsController,
  });

  final AppPreferencesController preferencesController;
  final AdminAuthController authController;
  final PlacesController placesController;
  final EventsController eventsController;
  final UsersController usersController;
  final StatsController statsController;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: preferencesController,
      builder: (context, _) {
        return MaterialApp(
          title: 'Campus UPIIT — Panel Administrativo',
          debugShowCheckedModeBanner: false,
          themeMode: preferencesController.themeMode,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: AuthGate(
            authController: authController,
            preferencesController: preferencesController,
            placesController: placesController,
            eventsController: eventsController,
            usersController: usersController,
            statsController: statsController,
          ),
        );
      },
    );
  }
}
