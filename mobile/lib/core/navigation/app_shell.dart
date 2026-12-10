import 'package:flutter/material.dart';

import '../../features/auth/services/auth_controller.dart';
import '../../features/catalog/services/places_controller.dart';
import '../../features/events/pages/events_feed_view.dart';
import '../../features/events/services/events_controller.dart';
import '../../features/events/widgets/event_detail_sheet.dart';
import '../../features/explore/pages/explore_page.dart';
import '../../features/map/pages/campus_map_slot.dart';
import '../../features/map/pages/qr_scanner_page.dart';
import '../../features/profile/pages/profile_page.dart';
import '../../features/visits/services/qr_visit_callback.dart';
import '../../features/visits/services/visits_controller.dart';
import '../notifications/local_notification_service.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';
import '../widgets/anchored_bottom_nav.dart';

/// Estructura principal autenticada:
/// - Barra superior limpia con acceso directo al lector QR y campana de eventos.
/// - Barra inferior anclada con 3 pestañas: `Explorar`, `Mapa` y `Tú`.
class AppShell extends StatefulWidget {
  const AppShell({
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

  /// `null` en modo conectado mientras no exista `SupabaseVisitRepository`.
  final VisitsController? visitsController;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _currentTab = 0;

  static const List<AnchoredNavDestination> _destinations =
      <AnchoredNavDestination>[
        AnchoredNavDestination(
          label: 'Explorar',
          icon: Icons.explore_outlined,
          selectedIcon: Icons.explore_rounded,
        ),
        AnchoredNavDestination(
          label: 'Mapa',
          icon: Icons.map_outlined,
          selectedIcon: Icons.map_rounded,
        ),
        AnchoredNavDestination(
          label: 'Tú',
          icon: Icons.person_outline_rounded,
          selectedIcon: Icons.person_rounded,
        ),
      ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    widget.authController.registerSignOutCleanup(
      widget.eventsController.stopAndClear,
    );
    widget.authController.registerSignOutCleanup(
      widget.placesController.stopAndClear,
    );
    // AuthGate crea un AppShell por sesión autenticada: aquí empieza la de visitas.
    final visits = widget.visitsController;
    if (visits != null) {
      visits.startSession(widget.authController.profile!.id);
      widget.authController.registerSignOutCleanup(visits.endSession);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await LocalNotificationService.instance.initialize(
        onNotificationTap: _handleNotificationTap,
      );
      if (widget.preferencesController.notificationsEnabled) {
        await LocalNotificationService.instance.requestPermissionsIfNeeded();
      }
      await Future.wait(<Future<void>>[
        widget.eventsController.startForAuthenticatedSession(),
        widget.placesController.startForAuthenticatedSession(),
      ]);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.authController.unregisterSignOutCleanup(
      widget.eventsController.stopAndClear,
    );
    widget.authController.unregisterSignOutCleanup(
      widget.placesController.stopAndClear,
    );
    final visits = widget.visitsController;
    if (visits != null) {
      widget.authController.unregisterSignOutCleanup(visits.endSession);
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Reconsulta actividades al volver a primer plano según guía de integración.
    if (state == AppLifecycleState.resumed) {
      widget.eventsController.refresh(silent: true);
      widget.placesController.refresh(silent: true);
    }
  }

  void _handleNotificationTap(String? eventId) {
    if (!mounted) return;
    if (eventId != null) {
      final target = widget.eventsController.findById(eventId);
      if (target != null) {
        widget.eventsController.markAllAsSeen();
        EventDetailSheet.show(context, target);
        return;
      }
    }
    _openEventsCenter();
  }

  void _openQrScanner() {
    final visits = widget.visitsController;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        // Escáner (Sprint 3) con el mismo PlacesController del catálogo y el mapa.
        builder: (_) => QrScannerPage(
          placesController: widget.placesController,
          onPlaceIdentified: visits == null
              ? null
              : qrVisitCallback(visits, context),
        ),
      ),
    );
  }

  void _openEventsCenter() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EventsCenterPage(controller: widget.eventsController),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: <Widget>[
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: palette.subtleFill,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: palette.border),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.explore_outlined,
                size: 16,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(width: 10),
            const Text('Campus UPIIT'),
          ],
        ),
        actions: <Widget>[
          IconButton(
            onPressed: _openQrScanner,
            tooltip: 'Escanear código QR',
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
          ListenableBuilder(
            listenable: widget.eventsController,
            builder: (context, _) {
              final hasUnread = widget.eventsController.hasUnread;

              return IconButton(
                onPressed: _openEventsCenter,
                tooltip: 'Actividades y avisos',
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Icon(
                      hasUnread
                          ? Icons.notifications_rounded
                          : Icons.notifications_none_rounded,
                    ),
                    if (hasUnread)
                      Positioned(
                        right: 1,
                        top: 1,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: palette.brandAccent,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 6),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.border),
        ),
      ),
      body: Padding(
        // Compensa la altura de la barra anclada inferior para no ocultar el final de las listas.
        padding: EdgeInsets.only(
          bottom: 54 + MediaQuery.of(context).padding.bottom,
        ),
        child: IndexedStack(
          index: _currentTab,
          children: <Widget>[
            ExplorePage(
              eventsController: widget.eventsController,
              placesController: widget.placesController,
            ),
            CampusMapSlot(placesController: widget.placesController),
            ProfilePage(
              authController: widget.authController,
              preferencesController: widget.preferencesController,
              placesController: widget.placesController,
              visitsController: widget.visitsController,
            ),
          ],
        ),
      ),
      bottomNavigationBar: AnchoredBottomNavBar(
        currentIndex: _currentTab,
        destinations: _destinations,
        onTap: (index) => setState(() => _currentTab = index),
      ),
    );
  }
}
