import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/place.dart';
import '../services/places_controller.dart';

/// Miniatura del lugar: usa `image_url` cuando existe y, si no hay foto o la
/// descarga falla, muestra un ícono sobrio según la categoría.
class PlaceThumbnail extends StatelessWidget {
  const PlaceThumbnail({
    super.key,
    required this.place,
    this.size = 64,
    this.borderRadius = 8,
  });

  final Place place;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final fallback = Container(
      width: size,
      height: size,
      color: palette.subtleFill,
      alignment: Alignment.center,
      child: Icon(
        place.categoryIcon,
        size: size * 0.38,
        color: palette.textSecondary,
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: place.imageUrl == null
            ? fallback
            : Image.network(
                place.imageUrl!,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : fallback,
              ),
      ),
    );
  }
}

/// Botón para guardar / quitar un lugar de favoritos. Se actualiza al instante
/// y muestra un aviso discreto si el cambio no se pudo completar.
class FavoriteToggleButton extends StatelessWidget {
  const FavoriteToggleButton({
    super.key,
    required this.controller,
    required this.place,
    this.size = 22,
  });

  final PlacesController controller;
  final Place place;
  final double size;

  static Future<void> toggle(
    BuildContext context,
    PlacesController controller,
    Place place,
  ) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await controller.toggleFavorite(place);
    } on FavoriteFailure catch (failure) {
      messenger
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final saved = controller.isFavorite(place.id);
        return IconButton(
          onPressed: controller.isFavoritePending(place.id)
              ? null
              : () => toggle(context, controller, place),
          tooltip: saved ? 'Quitar de guardados' : 'Guardar lugar',
          icon: Icon(
            saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
            size: size,
            color: saved ? palette.brandAccent : palette.textSecondary,
          ),
        );
      },
    );
  }
}

/// Tarjeta plana de un lugar para el catálogo y la lista de guardados.
class PlaceCard extends StatelessWidget {
  const PlaceCard({
    super.key,
    required this.place,
    required this.controller,
    required this.onTap,
  });

  final Place place;
  final PlacesController controller;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: palette.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
          child: Row(
            children: <Widget>[
              PlaceThumbnail(place: place),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      place.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            place.shortLocation,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      place.categoryLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.brandAccent,
                      ),
                    ),
                  ],
                ),
              ),
              FavoriteToggleButton(controller: controller, place: place),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mensaje centrado reutilizable para estados vacíos o de error.
class CatalogMessage extends StatelessWidget {
  const CatalogMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 56),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 36, color: palette.textMuted),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium,
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onAction,
              style: OutlinedButton.styleFrom(minimumSize: const Size(140, 40)),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Indicador de carga con el mismo estilo que el resto de la app.
class CatalogLoader extends StatelessWidget {
  const CatalogLoader({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: context.palette.textPrimary,
        ),
      ),
    );
  }
}
