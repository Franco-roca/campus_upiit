import 'package:flutter/material.dart';

import '../../features/auth/services/admin_auth_controller.dart';
import '../../features/dashboard/pages/dashboard_page.dart';
import '../../features/events/pages/events_page.dart';
import '../../features/events/services/events_controller.dart';
import '../../features/places/pages/places_page.dart';
import '../../features/places/services/places_controller.dart';
import '../../features/security/pages/security_account_page.dart';
import '../../features/stats/pages/stats_page.dart';
import '../../features/stats/services/stats_controller.dart';
import '../../features/users/pages/users_page.dart';
import '../../features/users/services/users_controller.dart';
import '../config/supabase_initializer.dart';
import '../theme/app_theme.dart';
import '../theme/theme_controller.dart';

class _NavDestinationItem {
  const _NavDestinationItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Contenedor responsivo principal del Panel Web Administrativo.
///
/// Adapta automáticamente la navegación a escritorio (>= 1024px), tableta
/// (600px - 1023px) y móvil (< 600px).
class AdminShell extends StatefulWidget {
  const AdminShell({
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
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  static const List<_NavDestinationItem> _items = <_NavDestinationItem>[
    _NavDestinationItem(
      label: 'Resumen',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
    ),
    _NavDestinationItem(
      label: 'Lugares',
      icon: Icons.place_outlined,
      selectedIcon: Icons.place,
    ),
    _NavDestinationItem(
      label: 'Eventos',
      icon: Icons.event_outlined,
      selectedIcon: Icons.event,
    ),
    _NavDestinationItem(
      label: 'Usuarios',
      icon: Icons.group_outlined,
      selectedIcon: Icons.group,
    ),
    _NavDestinationItem(
      label: 'Estadísticas',
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart,
    ),
    _NavDestinationItem(
      label: 'Seguridad',
      icon: Icons.security_outlined,
      selectedIcon: Icons.security,
    ),
  ];

  int _selectedIndex = 0;
  late final Future<void> Function() _cleanupCallback;

  @override
  void initState() {
    super.initState();
    _cleanupCallback = () async {
      await widget.placesController.stopAndClear();
      await widget.eventsController.stopAndClear();
      widget.usersController.clear();
      widget.statsController.clear();
    };
    widget.authController.registerSignOutCleanup(_cleanupCallback);
    _bootstrapData();
  }

  Future<void> _bootstrapData() async {
    await Future.wait<void>(<Future<void>>[
      widget.placesController.start(),
      widget.eventsController.start(),
      widget.usersController.refresh(),
      widget.statsController.refresh(),
    ]);
  }

  @override
  void dispose() {
    widget.authController.unregisterSignOutCleanup(_cleanupCallback);
    super.dispose();
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text(
          '¿Deseas cerrar tu sesión administrativa en este navegador?',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Salir'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.authController.signOut();
    }
  }

  Widget _buildCurrentPage() {
    return switch (_selectedIndex) {
      0 => DashboardPage(
          authController: widget.authController,
          placesController: widget.placesController,
          eventsController: widget.eventsController,
          usersController: widget.usersController,
          onNavigateSection: (i) => setState(() => _selectedIndex = i),
        ),
      1 => PlacesPage(
          placesController: widget.placesController,
          authController: widget.authController,
        ),
      2 => EventsPage(
          eventsController: widget.eventsController,
          placesController: widget.placesController,
          authController: widget.authController,
        ),
      3 => UsersPage(
          usersController: widget.usersController,
          authController: widget.authController,
        ),
      4 => StatsPage(statsController: widget.statsController),
      _ => SecurityAccountPage(
          authController: widget.authController,
          preferencesController: widget.preferencesController,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final brightness = Theme.of(context).brightness;
    final profile = widget.authController.profile;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isDesktop = width >= 1024;
        final isTablet = width >= 640 && width < 1024;
        final isMobile = width < 640;

        final topBar = Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: palette.background,
            border: Border(bottom: BorderSide(color: palette.border)),
          ),
          child: Row(
            children: <Widget>[
              if (isMobile)
                Builder(
                  builder: (ctx) => IconButton(
                    tooltip: 'Menú',
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                    icon: const Icon(Icons.menu),
                  ),
                ),
              Text(
                _items[_selectedIndex].label,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Spacer(),
              _ConnectionBadge(
                palette: palette,
                placesController: widget.placesController,
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: brightness == Brightness.dark
                    ? 'Modo claro'
                    : 'Modo oscuro',
                onPressed: () =>
                    widget.preferencesController.toggleTheme(brightness),
                icon: Icon(
                  brightness == Brightness.dark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                  size: 20,
                ),
              ),
              if (!isDesktop)
                IconButton(
                  tooltip: 'Cerrar sesión',
                  onPressed: _confirmSignOut,
                  icon: const Icon(Icons.logout, size: 20),
                ),
            ],
          ),
        );

        final bodyContent = Expanded(
          child: Column(
            children: <Widget>[
              topBar,
              Expanded(
                child: Padding(
                  padding: EdgeInsets.all(isMobile ? 14 : 24),
                  child: _buildCurrentPage(),
                ),
              ),
            ],
          ),
        );

        return Scaffold(
          drawer: isMobile
              ? Drawer(
                  child: _SidebarContent(
                    palette: palette,
                    items: _items,
                    selectedIndex: _selectedIndex,
                    profileName: profile?.name ?? 'Administrador',
                    profileEmail: profile?.email ?? '',
                    profileInitials: profile?.initials ?? 'A',
                    onSelect: (i) {
                      setState(() => _selectedIndex = i);
                      Navigator.of(context).pop();
                    },
                    onSignOut: _confirmSignOut,
                  ),
                )
              : null,
          body: SafeArea(
            child: Row(
              children: <Widget>[
                if (isDesktop)
                  Container(
                    width: 248,
                    decoration: BoxDecoration(
                      color: palette.surface,
                      border: Border(right: BorderSide(color: palette.border)),
                    ),
                    child: _SidebarContent(
                      palette: palette,
                      items: _items,
                      selectedIndex: _selectedIndex,
                      profileName: profile?.name ?? 'Administrador',
                      profileEmail: profile?.email ?? '',
                      profileInitials: profile?.initials ?? 'A',
                      onSelect: (i) => setState(() => _selectedIndex = i),
                      onSignOut: _confirmSignOut,
                    ),
                  )
                else if (isTablet)
                  Container(
                    decoration: BoxDecoration(
                      border: Border(right: BorderSide(color: palette.border)),
                    ),
                    child: NavigationRail(
                      selectedIndex: _selectedIndex,
                      backgroundColor: palette.surface,
                      labelType: NavigationRailLabelType.all,
                      onDestinationSelected: (i) =>
                          setState(() => _selectedIndex = i),
                      destinations: _items
                          .map(
                            (item) => NavigationRailDestination(
                              icon: Icon(item.icon),
                              selectedIcon: Icon(item.selectedIcon),
                              label: Text(item.label),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                bodyContent,
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SidebarContent extends StatelessWidget {
  const _SidebarContent({
    required this.palette,
    required this.items,
    required this.selectedIndex,
    required this.profileName,
    required this.profileEmail,
    required this.profileInitials,
    required this.onSelect,
    required this.onSignOut,
  });

  final AppPalette palette;
  final List<_NavDestinationItem> items;
  final int selectedIndex;
  final String profileName;
  final String profileEmail;
  final String profileInitials;
  final ValueChanged<int> onSelect;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
          child: Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Image.asset(
                        'assets/images/logo_ipn.jpg',
                        height: 28,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(width: 6),
                      Image.asset(
                        'assets/images/logo_upiit.jpg',
                        height: 24,
                        fit: BoxFit.contain,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Campus UPIIT', style: textTheme.titleSmall),
                    Text('Panel Web', style: textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        Divider(color: palette.border),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final selected = index == selectedIndex;
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Material(
                  color: selected ? palette.subtleFill : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => onSelect(index),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            selected ? item.selectedIcon : item.icon,
                            size: 20,
                            color: selected
                                ? palette.brandAccent
                                : palette.textSecondary,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            item.label,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? palette.textPrimary
                                  : palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        Divider(color: palette.border),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: palette.brandAccent,
                    foregroundColor: Colors.white,
                    child: Text(
                      profileInitials,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          profileName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall,
                        ),
                        Text(
                          profileEmail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onSignOut,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(38),
                ),
                icon: const Icon(Icons.logout, size: 17),
                label: const Text('Cerrar sesión'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ConnectionBadge extends StatelessWidget {
  const _ConnectionBadge({
    required this.palette,
    required this.placesController,
  });

  final AppPalette palette;
  final PlacesController placesController;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: placesController,
      builder: (context, _) {
        final isLive = SupabaseInitializer.isReady;
        final rt = placesController.isRealtimeConnected;

        final label = !isLive
            ? 'Demo local'
            : (rt ? 'Realtime activo' : 'Supabase conectado');
        final color = !isLive
            ? palette.warningText
            : (rt ? palette.successText : palette.textSecondary);
        final bg = !isLive
            ? palette.warningSurface
            : (rt ? palette.successSurface : palette.subtleFill);

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.circle, size: 8, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
