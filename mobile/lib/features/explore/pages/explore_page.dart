import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../catalog/pages/places_catalog_slot.dart';
import '../../catalog/services/places_controller.dart';
import '../../events/pages/events_feed_view.dart';
import '../../events/services/events_controller.dart';

/// Pestaña "Explorar": combina el catálogo de instalaciones (Persona 3) con
/// las actividades próximas del campus (Persona 2) mediante chips rectangulares
/// discretos estilo YouTube, manteniendo ambos módulos desacoplados en código.
class ExplorePage extends StatefulWidget {
  const ExplorePage({
    super.key,
    required this.eventsController,
    required this.placesController,
  });

  final EventsController eventsController;
  final PlacesController placesController;

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  int _selectedSection = 0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: <Widget>[
              _FilterChipButton(
                label: 'Instalaciones',
                selected: _selectedSection == 0,
                onTap: () => setState(() => _selectedSection = 0),
              ),
              const SizedBox(width: 8),
              ListenableBuilder(
                listenable: widget.eventsController,
                builder: (context, _) {
                  final count = widget.eventsController.events.length;
                  final label = count > 0
                      ? 'Próximos eventos ($count)'
                      : 'Próximos eventos';
                  return _FilterChipButton(
                    label: label,
                    selected: _selectedSection == 1,
                    onTap: () {
                      setState(() => _selectedSection = 1);
                      widget.eventsController.markAllAsSeen();
                    },
                  );
                },
              ),
            ],
          ),
        ),
        Divider(height: 1, color: palette.border),
        Expanded(
          child: IndexedStack(
            index: _selectedSection,
            children: <Widget>[
              PlacesCatalogSlot(controller: widget.placesController),
              EventsFeedView(controller: widget.eventsController),
            ],
          ),
        ),
      ],
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return InkWell(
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
    );
  }
}
