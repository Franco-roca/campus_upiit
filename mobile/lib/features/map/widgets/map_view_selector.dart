import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/campus_map_views.dart';

/// Selector horizontal de las cinco vistas, con el mismo estilo de fichas que
/// el resto de la aplicación (ExplorePage).
class MapViewSelector extends StatelessWidget {
  const MapViewSelector({
    super.key,
    required this.views,
    required this.selectedId,
    required this.onSelected,
  });

  final List<CampusMapView> views;
  final String selectedId;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(
        children: <Widget>[
          for (var i = 0; i < views.length; i++)
            Padding(
              padding: EdgeInsets.only(right: i == views.length - 1 ? 0 : 8),
              child: _ViewChip(
                key: ValueKey<String>('map-view-chip-${views[i].id}'),
                label: views[i].title,
                selected: views[i].id == selectedId,
                palette: palette,
                onTap: () => onSelected(views[i].id),
              ),
            ),
        ],
      ),
    );
  }
}

class _ViewChip extends StatefulWidget {
  const _ViewChip({
    super.key,
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppPalette palette;
  final VoidCallback onTap;

  @override
  State<_ViewChip> createState() => _ViewChipState();
}

class _ViewChipState extends State<_ViewChip> {
  @override
  void didUpdateWidget(_ViewChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Si la vista cambia desde el mapa general, la ficha seleccionada se
    // desplaza a la vista en pantallas estrechas.
    if (widget.selected && !oldWidget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Scrollable.ensureVisible(
          context,
          alignment: 0.5,
          duration: const Duration(milliseconds: 200),
        );
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final selected = widget.selected;
    final palette = widget.palette;
    final onTap = widget.onTap;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? palette.primaryActionBg : palette.subtleFill,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? palette.primaryActionFg : palette.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
