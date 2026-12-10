import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/place.dart';
import '../services/places_controller.dart';
import '../services/webar_launcher.dart';
import '../widgets/place_widgets.dart';

/// Firma del visor 3D / realidad aumentada que conectará el módulo AR.
typedef PlaceModelViewerLauncher = Future<void> Function(
  BuildContext context,
  Place place,
);

/// Firma de la acción "Ver en el mapa" que conecta el módulo del mapa (Sprint 3).
typedef PlaceMapLauncher = Future<void> Function(
  BuildContext context,
  PlacesController controller,
  Place place,
);

/// Pantalla de información completa de un lugar del campus.
///
/// Se mantiene sincronizada con [PlacesController]: si el lugar cambia en el
/// panel web se actualiza sola, y si se desactiva muestra un aviso.
class PlaceDetailPage extends StatelessWidget {
  const PlaceDetailPage({
    super.key,
    required this.controller,
    required this.initialPlace,
    this.showMapAction = true,
  });

  final PlacesController controller;
  final Place initialPlace;

  /// `false` cuando la ficha se abre desde el propio mapa, para no encadenar
  /// mapa -> ficha -> mapa.
  final bool showMapAction;

  /// PUNTO DE EXTENSIÓN PARA EL MAPA (Sprint 3).
  ///
  /// Si se asigna (en `main.dart`), la ficha muestra "Ver en el mapa" para los
  /// lugares activos que [canShowOnMap] acepte (con coordenadas válidas y un
  /// plano asociado). Mientras sea `null`, el botón no aparece.
  static PlaceMapLauncher? mapLauncher;

  /// Indica si un lugar puede ubicarse en el mapa.
  static bool Function(Place place)? canShowOnMap;

  /// PUNTO DE EXTENSIÓN PARA EL MÓDULO AR.
  ///
  /// Si es `null`, el botón "Ver en 3D" abre el módulo WebAR del Sprint 4
  /// mediante [WebArLauncher] usando `WEBAR_BASE_URL` y `place.qrCode`.
  /// Puede sobrescribirse en pruebas o integraciones específicas.
  static PlaceModelViewerLauncher? modelViewerLauncher;

  static Future<void> open(
    BuildContext context, {
    required PlacesController controller,
    required Place place,
    bool showMapAction = true,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlaceDetailPage(
          controller: controller,
          initialPlace: place,
          showMapAction: showMapAction,
        ),
      ),
    );
  }

  Future<void> _openModel(BuildContext context, Place place) async {
    final launcher = modelViewerLauncher;
    if (launcher != null) {
      await launcher(context, place);
      return;
    }
    final result = await WebArLauncher.openPlace(place);
    if (!result.isSuccess && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              result.message ??
                  'No se pudo abrir el visor 3D/AR para esta instalación.',
            ),
          ),
        );
    }
  }

  /// Acción "Ver en el mapa" o null si no corresponde mostrarla.
  VoidCallback? _mapAction(BuildContext context, Place place) {
    final launcher = mapLauncher;
    final canShow = canShowOnMap;
    if (!showMapAction || launcher == null || canShow == null) return null;
    if (!place.active || !canShow(place)) return null;
    return () => launcher(context, controller, place);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final live = controller.findById(initialPlace.id);
        // Si el catálogo aún no cargó, se usa el dato con el que se abrió.
        final unavailable =
            live == null && controller.hasLoaded && !controller.isLoading;
        final place = live ?? initialPlace;

        return Scaffold(
          appBar: AppBar(
            title: Text(
              place.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: <Widget>[
              if (!unavailable)
                FavoriteToggleButton(controller: controller, place: place),
              const SizedBox(width: 4),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, color: palette.border),
            ),
          ),
          body: unavailable
              ? const Center(
                  child: CatalogMessage(
                    icon: Icons.location_off_outlined,
                    title: 'Este lugar ya no está disponible',
                    message: 'La información de esta instalación fue retirada de la guía del campus.',
                  ),
                )
              : _DetailBody(
                  place: place,
                  controller: controller,
                  onOpenModel: () => _openModel(context, place),
                  onOpenMap: _mapAction(context, place),
                ),
        );
      },
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.place,
    required this.controller,
    required this.onOpenModel,
    this.onOpenMap,
  });

  final Place place;
  final PlacesController controller;
  final VoidCallback onOpenModel;
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final saved = controller.isFavorite(place.id);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: <Widget>[
        _HeroImage(place: place),
        const SizedBox(height: 18),
        Text(
          place.categoryLabel,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: palette.brandAccent,
          ),
        ),
        const SizedBox(height: 6),
        Text(place.name, style: textTheme.titleLarge),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            children: <Widget>[
              _InfoRow(
                icon: Icons.map_outlined,
                label: 'Zona',
                value: place.zoneLabel,
              ),
              if (place.buildingLabel != null &&
                  place.buildingLabel != place.zoneLabel) ...<Widget>[
                Divider(height: 1, indent: 48, color: palette.border),
                _InfoRow(
                  icon: Icons.domain_outlined,
                  label: 'Edificio',
                  value: place.buildingLabel!,
                ),
              ],
              if (place.floor != null) ...<Widget>[
                Divider(height: 1, indent: 48, color: palette.border),
                _InfoRow(
                  icon: Icons.layers_outlined,
                  label: 'Nivel',
                  value: place.floorLabel,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('Acerca de este lugar', style: textTheme.titleSmall),
        const SizedBox(height: 6),
        Text(
          place.description.isEmpty
              ? 'Pronto agregaremos más información sobre esta instalación.'
              : place.description,
          style: textTheme.bodyMedium?.copyWith(height: 1.45),
        ),
        const SizedBox(height: 24),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: controller.isFavoritePending(place.id)
                    ? null
                    : () => FavoriteToggleButton.toggle(
                        context,
                        controller,
                        place,
                      ),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                icon: Icon(
                  saved
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  size: 18,
                ),
                label: Text(saved ? 'Guardado' : 'Guardar lugar'),
              ),
            ),
            if (place.hasModel) ...<Widget>[
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpenModel,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                  ),
                  icon: const Icon(Icons.view_in_ar_outlined, size: 18),
                  label: const Text('Ver en 3D'),
                ),
              ),
            ],
          ],
        ),
        if (!place.hasModel) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            key: const ValueKey<String>('place-detail-no-model-notice'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.subtleFill,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.view_in_ar_outlined,
                  size: 18,
                  color: palette.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Esta instalación aún no cuenta con modelo 3D disponible.',
                    style: textTheme.bodySmall?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (onOpenMap != null) ...<Widget>[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            key: const ValueKey<String>('place-detail-open-map'),
            onPressed: onOpenMap,
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
            icon: const Icon(Icons.map_outlined, size: 18),
            label: const Text('Ver en el mapa'),
          ),
        ],
      ],
    );
  }
}

class _HeroImage extends StatelessWidget {
  const _HeroImage({required this.place});

  final Place place;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final placeholder = Container(
      color: palette.subtleFill,
      alignment: Alignment.center,
      child: Icon(place.categoryIcon, size: 44, color: palette.textMuted),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: place.imageUrl == null
            ? placeholder
            : Image.network(
                place.imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : placeholder,
              ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: palette.textSecondary),
          const SizedBox(width: 14),
          Text(label, style: textTheme.bodyMedium),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: textTheme.bodyMedium?.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
