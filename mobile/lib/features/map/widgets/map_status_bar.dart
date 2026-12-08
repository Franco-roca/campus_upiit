import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../catalog/models/place.dart';
import '../state/campus_map_controller.dart';

/// Franja de estado sobre el plano: carga, error con reintento, datos
/// posiblemente desactualizados, lista vacía, aviso de datos de demostración y
/// lugares sin ubicación en el plano.
class MapStatusBar extends StatelessWidget {
  const MapStatusBar({super.key, required this.controller, required this.onRetry});

  final CampusMapController controller;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final small = textTheme.bodySmall?.copyWith(color: palette.textSecondary);

    final estado = controller.status;
    if (estado == MapLoadStatus.error || estado == MapLoadStatus.stale) {
      final desactualizado = estado == MapLoadStatus.stale;
      return Container(
        key: ValueKey<String>(desactualizado ? 'map-status-stale' : 'map-status-error'),
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
        decoration: BoxDecoration(
          color: palette.dangerSurface,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.error_outline_rounded, size: 18, color: palette.dangerText),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                desactualizado
                    ? 'No se pudo actualizar la información. Los lugares mostrados podrían estar desactualizados.'
                    : controller.errorMessage ?? 'No se pudieron cargar los lugares.',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(color: palette.dangerText),
              ),
            ),
            TextButton(
              key: const ValueKey<String>('map-retry'),
              onPressed: onRetry,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    final children = <Widget>[];
    if (controller.status == MapLoadStatus.loading) {
      children.add(
        Expanded(
          child: Text(
            'Cargando lugares…',
            key: const ValueKey<String>('map-status-loading'),
            style: small,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    } else if (controller.view.navigationOnly) {
      children.add(
        Expanded(
          child: Text(
            'Toca una zona del mapa para abrir su plano.',
            style: small,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    } else {
      final placed = controller.placedInView.length;
      final total = controller.placesInView.length;
      children.add(
        Expanded(
          child: Text(
            total == 0
                ? 'No hay lugares activos con ubicación en este plano.'
                : placed == 1
                    ? '1 lugar en este plano'
                    : '$placed lugares en este plano',
            key: const ValueKey<String>('map-status-count'),
            style: small,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
      final unplaced = controller.unplacedInView;
      if (unplaced.isNotEmpty) {
        children.add(
          TextButton(
            key: const ValueKey<String>('map-unplaced'),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: () => _showUnplaced(context, unplaced),
            child: Text('${unplaced.length} sin ubicación'),
          ),
        );
      }
    }
    if (controller.isDemo) {
      children.add(
        // Ancho máximo en lugar de flex: queda a la derecha y no desborda.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 170),
          child: Container(
            key: const ValueKey<String>('map-demo-badge'),
            margin: const EdgeInsets.only(left: 8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: palette.subtleFill,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: palette.border),
            ),
            child: Text(
              'Datos de demostración',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelSmall?.copyWith(color: palette.textSecondary),
            ),
          ),
        ),
      );
    }
    // En pantallas bajas (teléfono en horizontal) la franja se compacta.
    final compacta = MediaQuery.sizeOf(context).height < 500;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, compacta ? 2 : 8, 16, 0),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: compacta ? 22 : 28),
        child: Row(children: children),
      ),
    );
  }

  void _showUnplaced(BuildContext context, List<Place> places) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          key: const ValueKey<String>('map-unplaced-list'),
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: <Widget>[
            Text(
              'Sin ubicación en el plano',
              style: Theme.of(sheetContext).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Estos lugares no tienen coordenadas válidas todavía.',
              style: Theme.of(sheetContext).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            for (final place in places)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(place.name),
                subtitle: Text(place.categoryLabel),
              ),
          ],
        ),
      ),
    );
  }
}
