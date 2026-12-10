import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/admin_shell.dart';
import '../../events/services/events_controller.dart';
import '../../places/services/places_controller.dart';
import '../../stats/services/stats_controller.dart';
import '../../users/services/users_controller.dart';
import '../services/admin_auth_controller.dart';
import 'admin_login_page.dart';
import 'reset_password_page.dart';

/// Enrutador raíz según el estado de autenticación, rol administrativo y 2FA.
class AuthGate extends StatelessWidget {
  const AuthGate({
    super.key,
    required this.authController,
    required this.preferencesController,
    required this.placesController,
    required this.eventsController,
    required this.usersController,
    required this.statsController,
  });

  final AdminAuthController authController;
  final AppPreferencesController preferencesController;
  final PlacesController placesController;
  final EventsController eventsController;
  final UsersController usersController;
  final StatsController statsController;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListenableBuilder(
      listenable: authController,
      builder: (context, _) {
        if (authController.isInitializing) {
          return Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: palette.textPrimary,
              ),
            ),
          );
        }

        if (authController.isPasswordRecoveryPending) {
          return ResetPasswordPage(authController: authController);
        }

        if (!authController.isAuthenticated) {
          return AdminLoginPage(
            authController: authController,
            preferencesController: preferencesController,
          );
        }

        return AdminShell(
          authController: authController,
          preferencesController: preferencesController,
          placesController: placesController,
          eventsController: eventsController,
          usersController: usersController,
          statsController: statsController,
        );
      },
    );
  }
}
