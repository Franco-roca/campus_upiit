import 'package:flutter/material.dart';

import '../../../core/navigation/app_shell.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../catalog/services/places_controller.dart';
import '../../events/services/events_controller.dart';
import '../../visits/services/visits_controller.dart';
import '../services/auth_controller.dart';
import 'login_page.dart';
import 'reset_password_page.dart';

/// Decide de forma reactiva qué vista raíz mostrar según el estado de sesión.
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.authController,
    required this.preferencesController,
    required this.eventsController,
    required this.placesController,
    this.visitsController,
  });

  final AuthController authController;
  final AppPreferencesController preferencesController;
  final EventsController eventsController;
  final PlacesController placesController;
  final VisitsController? visitsController;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListenableBuilder(
      listenable: authController,
      builder: (context, _) {
        if (authController.isInitializing) {
          return Scaffold(
            body: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: palette.textPrimary,
                ),
              ),
            ),
          );
        }

        if (authController.isPasswordRecoveryPending) {
          return ResetPasswordPage(authController: authController);
        }

        if (!authController.isAuthenticated) {
          return LoginPage(authController: authController);
        }

        return AppShell(
          authController: authController,
          preferencesController: preferencesController,
          eventsController: eventsController,
          placesController: placesController,
          visitsController: visitsController,
        );
      },
    );
  }
}
