import 'package:flutter/material.dart';

import '../../../core/config/supabase_initializer.dart';
import '../../../core/theme/app_theme.dart';
import '../../catalog/models/place.dart';
import '../../catalog/pages/place_detail_page.dart';
import '../../catalog/services/places_controller.dart';
import '../data/campus_map_views.dart';
import '../state/campus_map_controller.dart';
import '../widgets/campus_plan_viewer.dart';
import '../widgets/map_status_bar.dart';
import '../widgets/map_view_selector.dart';

/// Acción al seleccionar un lugar. Por defecto abre la ficha compartida
/// ([PlaceDetailPage]) sin la acción "Ver en el mapa".
typedef MapPlaceSelectedCallback = void Function(
  BuildContext context,
  Place place,
  bool isDemo,
);

/// Plano interactivo del campus (Sprint 3), en la pestaña Mapa de AppShell y en
/// la pantalla "Ver en el mapa".
///
/// Cinco vistas: mapa general (inicial, solo navegación), planta baja, planta
/// alta, zona exterior y patio de maniobras. Los lugares vienen del
/// [PlacesController] compartido (la misma instancia de Explorar y Perfil): el
/// mapa no consulta Supabase por su cuenta. AppShell lo mantiene vivo en un
/// IndexedStack, así que la vista se conserva al cambiar de pestaña.
class CampusMapSlot extends StatefulWidget {
  const CampusMapSlot({
    super.key,
    required this.placesController,
    this.focusPlace,
    this.onPlaceSelected,
    this.planBuilder,
    this.isDemo,
  });

  /// Controlador compartido del catálogo (no se libera al desmontar el mapa).
  final PlacesController placesController;

  /// Lugar a enfocar al abrir (pantalla "Ver en el mapa").
  final Place? focusPlace;

  /// Acción al tocar un marcador; si es null se abre la ficha compartida.
  final MapPlaceSelectedCallback? onPlaceSelected;

  /// Dibujo del plano; si es null se usa el SVG de assets/maps/ (útil en pruebas).
  final MapPlanBuilder? planBuilder;

  /// Modo demostración; si es null se deduce de [SupabaseInitializer].
  final bool? isDemo;

  @override
  State<CampusMapSlot> createState() => _CampusMapSlotState();
}

class _CampusMapSlotState extends State<CampusMapSlot> {
  /// Fondo claro fijo de los planos: sus colores y etiquetas están pensados
  /// para papel claro, también en modo oscuro. Es el mismo blanco del
  /// rectángulo de fondo de los SVG, así no se nota el borde del dibujo.
  static const Color planPaper = Color(0xFFFFFFFF);

  late final CampusMapController _controller = CampusMapController(
    places: widget.placesController,
    isDemo: widget.isDemo ?? !SupabaseInitializer.isReady,
  );

  @override
  void initState() {
    super.initState();
    final foco = widget.focusPlace;
    if (foco != null) _controller.focusOn(foco);
  }

  @override
  void didUpdateWidget(CampusMapSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Si se reutiliza el mapa con otro lugar a enfocar, se vuelve a enfocar.
    final foco = widget.focusPlace;
    if (foco != null && foco.id != oldWidget.focusPlace?.id) {
      _controller.focusOn(foco);
    }
  }

  @override
  void dispose() {
    // Solo el estado visual: el PlacesController compartido sigue vivo.
    _controller.dispose();
    super.dispose();
  }

  void _onPlaceTap(Place place) {
    _controller.selectPlace(place);
    final handler = widget.onPlaceSelected;
    if (handler != null) {
      handler(context, place, _controller.isDemo);
      return;
    }
    // Ficha compartida del catálogo; sin "Ver en el mapa" porque ya estamos en él.
    PlaceDetailPage.open(
      context,
      controller: widget.placesController,
      place: place,
      showMapAction: false,
    );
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
            MapStatusBar(controller: _controller, onRetry: _controller.retry),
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
                      focusPlaceId: _controller.focusPlaceId,
                      focusToken: _controller.focusToken,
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
