import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../data/campus_map_views.dart';
import '../data/map_place.dart';
import '../data/map_places_source.dart';
import '../state/campus_map_controller.dart';
import '../widgets/campus_plan_viewer.dart';
import '../widgets/map_status_bar.dart';
import '../widgets/map_view_selector.dart';
import '../widgets/place_preview_sheet.dart';

/// Acción al seleccionar un lugar. Por defecto abre la ficha provisional;
/// después se conectará la ficha compartida del catálogo.
typedef MapPlaceSelectedCallback = void Function(
  BuildContext context,
  MapPlace place,
  bool isDemo,
);

/// Plano interactivo del campus (Sprint 3), dentro de la pestaña Mapa de AppShell.
///
/// Cinco vistas: mapa general (inicial, solo navegación), planta baja, planta
/// alta, zona exterior y patio de maniobras. Los lugares llegan de
/// [MapPlacesSource]: demostración sin `.env`, Supabase con `.env`.
/// AppShell lo mantiene vivo en un IndexedStack, así que la vista seleccionada
/// se conserva al cambiar de pestaña.
class CampusMapSlot extends StatefulWidget {
  const CampusMapSlot({
    super.key,
    this.source,
    this.onPlaceSelected,
    this.planBuilder,
  });

  /// Fuente de lugares; si es null se elige según el entorno.
  final MapPlacesSource? source;

  /// Acción al tocar un marcador; si es null se abre la ficha provisional.
  final MapPlaceSelectedCallback? onPlaceSelected;

  /// Dibujo del plano; si es null se usa el SVG de assets/maps/ (útil en pruebas).
  final MapPlanBuilder? planBuilder;

  @override
  State<CampusMapSlot> createState() => _CampusMapSlotState();
}

class _CampusMapSlotState extends State<CampusMapSlot> {
  /// Fondo claro fijo de los planos: sus colores y etiquetas están pensados
  /// para papel claro, también en modo oscuro. Es el mismo blanco del
  /// rectángulo de fondo de los SVG, así no se nota el borde del dibujo.
  static const Color planPaper = Color(0xFFFFFFFF);

  late final CampusMapController _controller = CampusMapController(
    source: widget.source ?? MapPlacesSource.forCurrentEnvironment(),
  );

  @override
  void initState() {
    super.initState();
    _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onPlaceTap(MapPlace place) {
    _controller.selectPlace(place);
    final handler = widget.onPlaceSelected ??
        (BuildContext ctx, MapPlace p, bool demo) =>
            showPlacePreviewSheet(ctx, p, isDemo: demo);
    handler(context, place, _controller.isDemo);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    // En pantallas bajas (teléfono en horizontal) se reducen los márgenes.
    final shortScreen = MediaQuery.sizeOf(context).height < 500;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final view = _controller.view;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            MapViewSelector(
              views: CampusMapViews.all,
              selectedId: view.id,
              onSelected: _controller.selectView,
            ),
            Divider(height: 1, color: palette.border),
            MapStatusBar(controller: _controller, onRetry: _controller.load),
            Expanded(
              child: Padding(
                padding: shortScreen
                    ? const EdgeInsets.fromLTRB(16, 4, 16, 6)
                    : const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Container(
                  key: const ValueKey<String>('map-plan-card'),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: planPaper,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.border),
                  ),
                  child: Semantics(
                    label: 'Plano: ${view.title}',
                    container: true,
                    child: CampusPlanViewer(
                      view: view,
                      places: _controller.placedInView,
                      selectedPlaceId: _controller.selectedPlace?.id,
                      markerColor: palette.brandAccent,
                      onPlaceTap: _onPlaceTap,
                      onHotspotTap: (hotspot) =>
                          _controller.selectView(hotspot.targetViewId),
                      planBuilder: widget.planBuilder,
                      markersVisible: _controller.markersVisible,
                      onToggleMarkers: _controller.toggleMarkers,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
