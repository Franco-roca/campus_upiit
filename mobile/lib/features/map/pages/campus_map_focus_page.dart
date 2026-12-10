import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../catalog/models/place.dart';
import '../../catalog/services/places_controller.dart';
import '../widgets/campus_plan_viewer.dart';
import 'campus_map_slot.dart';

/// Pantalla "Ver en el mapa": el mismo módulo del mapa, enfocado en un lugar.
///
/// Se abre desde la ficha compartida ([PlaceDetailPage.mapLauncher]) y se
/// cierra con Atrás, volviendo a esa ficha. Al tocar un marcador se abre la
/// ficha sin "Ver en el mapa", por lo que no se encadenan pantallas.
class CampusMapFocusPage extends StatelessWidget {
  const CampusMapFocusPage({
    super.key,
    required this.controller,
    required this.place,
    this.planBuilder,
    this.isDemo,
  });

  static const String routeName = 'campus-map-focus';

  final PlacesController controller;
  final Place place;
  final MapPlanBuilder? planBuilder;
  final bool? isDemo;

  /// Firma compatible con `PlaceMapLauncher` de la ficha compartida.
  static Future<void> open(
    BuildContext context,
    PlacesController controller,
    Place place,
  ) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: routeName),
        builder: (_) => CampusMapFocusPage(controller: controller, place: place),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: Text(place.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.border),
        ),
      ),
      body: SafeArea(
        top: false,
        child: CampusMapSlot(
          placesController: controller,
          focusPlace: place,
          planBuilder: planBuilder,
          isDemo: isDemo,
        ),
      ),
    );
  }
}
