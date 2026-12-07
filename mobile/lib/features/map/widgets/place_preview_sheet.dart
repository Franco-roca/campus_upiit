import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/map_place.dart';

/// Ficha PROVISIONAL mínima de un lugar seleccionado en el mapa.
///
/// Se sustituirá por la ficha compartida del catálogo (acordada con Sprint 2)
/// pasando otro `onPlaceSelected` a CampusMapSlot. No registra visitas, no
/// guarda favoritos y no abre AR.
Future<void> showPlacePreviewSheet(
  BuildContext context,
  MapPlace place, {
  required bool isDemo,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => PlacePreviewSheet(place: place, isDemo: isDemo),
  );
}

class PlacePreviewSheet extends StatelessWidget {
  const PlacePreviewSheet({super.key, required this.place, required this.isDemo});

  final MapPlace place;
  final bool isDemo;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        key: const ValueKey<String>('map-place-preview'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(place.name, style: textTheme.titleMedium),
            const SizedBox(height: 10),
            _Row(icon: Icons.category_outlined, text: place.categoryLabel),
            const SizedBox(height: 6),
            _Row(icon: Icons.place_outlined, text: place.locationLabel),
            const SizedBox(height: 14),
            Text(
              isDemo
                  ? 'Ficha provisional del mapa · datos de demostración'
                  : 'Ficha provisional del mapa',
              style: textTheme.bodySmall?.copyWith(color: palette.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      children: <Widget>[
        Icon(icon, size: 18, color: palette.textSecondary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}
