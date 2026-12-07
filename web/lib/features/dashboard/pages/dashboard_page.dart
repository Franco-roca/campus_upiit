import 'package:flutter/material.dart';

import '../../../core/config/supabase_initializer.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/status_banner.dart';
import '../../auth/services/admin_auth_controller.dart';
import '../../events/services/events_controller.dart';
import '../../places/services/places_controller.dart';
import '../../users/services/users_controller.dart';

/// Vista principal de resumen del Panel Administrativo.
class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.authController,
    required this.placesController,
    required this.eventsController,
    required this.usersController,
    required this.onNavigateSection,
  });

  final AdminAuthController authController;
  final PlacesController placesController;
  final EventsController eventsController;
  final UsersController usersController;
  final ValueChanged<int> onNavigateSection;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        authController,
        placesController,
        eventsController,
        usersController,
      ]),
      builder: (context, _) {
        final places = placesController.places;
        final activePlaces = places.where((p) => p.active).length;
        final placesWithModel = places.where((p) => p.hasModel).length;
        final activeEvents =
            eventsController.events.where((e) => e.active).length;
        final usersCount = usersController.users.length;
        final placesWithImages = places.where((p) => p.hasImage).toList();

        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Hola, ${authController.profile?.name ?? 'Administrador'}',
                style: textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              if (placesWithImages.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: palette.elevatedSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.school_outlined,
                        color: palette.brandAccent,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Bienvenido al Panel de Administrador de la Guía Interactiva del Campus UPIIT.',
                          style: textTheme.titleSmall,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Recorrido visual del catálogo',
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 160,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: placesWithImages.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final place = placesWithImages[index];
                          return Container(
                            width: 220,
                            decoration: BoxDecoration(
                              color: palette.elevatedSurface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: palette.border),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Expanded(
                                  child: Image.network(
                                    place.imageUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      color: palette.subtleFill,
                                      alignment: Alignment.center,
                                      child: Icon(
                                        Icons.broken_image_outlined,
                                        color: palette.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        place.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelLarge,
                                      ),
                                      Text(
                                        place.zone ?? 'Campus UPIIT',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 16),
              if (!SupabaseInitializer.isReady) ...<Widget>[
                const StatusBanner(
                  title: 'Modo demostración local activo',
                  message:
                      'Para conectar en vivo con la base de datos de Sprint 1, configura SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY en web/.env.',
                  tone: BannerTone.warning,
                ),
                const SizedBox(height: 16),
              ],
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  _SummaryCard(
                    palette: palette,
                    icon: Icons.place_outlined,
                    title: 'Lugares activos',
                    value: '$activePlaces / ${places.length}',
                    subtitle: 'Catálogo sincronizado',
                    onTap: () => onNavigateSection(1),
                  ),
                  _SummaryCard(
                    palette: palette,
                    icon: Icons.view_in_ar_outlined,
                    title: 'Modelos 3D (.glb)',
                    value: '$placesWithModel',
                    subtitle: 'Listos para WebAR',
                    onTap: () => onNavigateSection(1),
                  ),
                  _SummaryCard(
                    palette: palette,
                    icon: Icons.event_outlined,
                    title: 'Eventos activos',
                    value: '$activeEvents',
                    subtitle: 'Cartelera del campus',
                    onTap: () => onNavigateSection(2),
                  ),
                  _SummaryCard(
                    palette: palette,
                    icon: Icons.group_outlined,
                    title: 'Usuarios',
                    value: '$usersCount',
                    subtitle: 'Perfiles registrados',
                    onTap: () => onNavigateSection(3),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Accesos rápidos', style: textTheme.titleMedium),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: <Widget>[
                          FilledButton.icon(
                            onPressed: () => onNavigateSection(1),
                            icon: const Icon(Icons.edit_location_alt_outlined,
                                size: 18),
                            label: const Text('Administrar lugares'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => onNavigateSection(2),
                            icon: const Icon(Icons.event_available_outlined,
                                size: 18),
                            label: const Text('Gestionar eventos'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => onNavigateSection(3),
                            icon: const Icon(Icons.manage_accounts_outlined,
                                size: 18),
                            label: const Text('Gestionar usuarios'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => onNavigateSection(4),
                            icon: const Icon(Icons.bar_chart_outlined, size: 18),
                            label: const Text('Ver estadísticas'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.palette,
    required this.icon,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.onTap,
  });

  final AppPalette palette;
  final IconData icon;
  final String title;
  final String value;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 230,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: palette.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 20, color: palette.brandAccent),
                const SizedBox(width: 8),
                Expanded(child: Text(title, style: textTheme.titleSmall)),
              ],
            ),
            const SizedBox(height: 10),
            Text(value, style: textTheme.headlineMedium),
            const SizedBox(height: 2),
            Text(subtitle, style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
