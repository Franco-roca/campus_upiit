import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../catalog/models/place.dart';
import '../data/campus_map_views.dart';
import '../data/map_geometry.dart';
import 'map_marker.dart';
import 'map_zoom_controls.dart';

/// Construye el dibujo del plano. Se puede sustituir en pruebas.
typedef MapPlanBuilder = Widget Function(BuildContext context, CampusMapView view);

/// Visor de un plano: SVG dentro de un InteractiveViewer, marcadores anclados
/// por su punta y, en el mapa general, zonas táctiles de navegación.
///
/// Plano y marcadores usan el mismo [PlanLayout]: el SVG ocupa exactamente el
/// rectángulo del viewBox completo (sin recortes ni deformación) y cada marcador
/// se proyecta con la misma matriz del InteractiveViewer. Los marcadores se
/// dibujan fuera del visor para conservar su tamaño en pantalla.
class CampusPlanViewer extends StatefulWidget {
  const CampusPlanViewer({
    super.key,
    required this.view,
    required this.places,
    required this.selectedPlaceId,
    required this.markerColor,
    required this.onPlaceTap,
    required this.onHotspotTap,
    this.planBuilder,
    this.markersVisible = true,
    this.onToggleMarkers,
    this.focusPlaceId,
    this.focusToken = 0,
  });

  static const double minScale = 1;
  static const double maxScale = 8;
  static const double zoomStep = 1.6;
  static const double padding = 12;

  /// Zoom inicial al enfocar un lugar ("Ver en el mapa").
  static const double focusScale = 2.5;

  /// Matriz que amplía a [focusScale] y coloca [punto] (coordenadas del área
  /// sin zoom) cerca del centro. La traslación se limita al plano, de modo que
  /// el punto siempre queda dentro del área visible aunque esté en un borde.
  static Matrix4 focusMatrix(Size viewport, Offset punto, {double scale = focusScale}) {
    final s = scale.clamp(minScale, maxScale).toDouble();
    final tx = (viewport.width / 2 - s * punto.dx)
        .clamp(viewport.width * (1 - s), 0.0)
        .toDouble();
    // Algo por debajo del centro para dejar sitio al pin, que crece hacia arriba.
    final ty = (viewport.height * 0.58 - s * punto.dy)
        .clamp(viewport.height * (1 - s), 0.0)
        .toDouble();
    return Matrix4.identity()
      ..setEntry(0, 0, s)
      ..setEntry(1, 1, s)
      ..setEntry(0, 3, tx)
      ..setEntry(1, 3, ty);
  }

  /// Con poca altura y mucho ancho (teléfono en horizontal) los controles van
  /// en una columna a la derecha para dejar más alto al plano.
  static bool usesSideControls(Size area) =>
      area.height < 280 && area.width > area.height * 1.6;

  /// Escala inicial de los marcadores según el plano dibujado (sin zoom): en
  /// pantallas compactas o con planos horizontales en vertical el plano es
  /// pequeño y los marcadores a tamaño completo taparían sus etiquetas. Depende
  /// solo del tamaño a escala 1, así que no cambia al hacer zoom.
  static double markerScaleFor(Size canvas) {
    final lado = canvas.shortestSide;
    return (lado / 260).clamp(0.6, 1.0).toDouble();
  }

  final CampusMapView view;
  final List<Place> places;
  final String? selectedPlaceId;
  final Color markerColor;
  final ValueChanged<Place> onPlaceTap;
  final ValueChanged<CampusMapHotspot> onHotspotTap;
  final MapPlanBuilder? planBuilder;

  /// Solo visibilidad: ocultar no altera datos ni posiciones.
  final bool markersVisible;

  /// Si es null no se muestra el control (mapa general).
  final VoidCallback? onToggleMarkers;

  /// Lugar a enfocar; se aplica cada vez que cambia [focusToken].
  final String? focusPlaceId;
  final int focusToken;

  static Widget svgPlanBuilder(BuildContext context, CampusMapView view) {
    return SvgPicture.asset(
      view.asset,
      fit: BoxFit.fill,
      excludeFromSemantics: true,
      placeholderBuilder: (_) => const SizedBox.expand(),
    );
  }

  @override
  State<CampusPlanViewer> createState() => _CampusPlanViewerState();
}

class _CampusPlanViewerState extends State<CampusPlanViewer> {
  final TransformationController _transform = TransformationController();

  /// Último [CampusPlanViewer.focusToken] aplicado.
  int _focusAplicado = 0;

  @override
  void initState() {
    super.initState();
    _transform.addListener(_onTransformChanged);
  }

  @override
  void didUpdateWidget(CampusPlanViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.view.id != widget.view.id) {
      _transform.value = Matrix4.identity();
    }
  }

  @override
  void dispose() {
    _transform.removeListener(_onTransformChanged);
    _transform.dispose();
    super.dispose();
  }

  void _onTransformChanged() => setState(() {});

  double get _scale => _transform.value.getMaxScaleOnAxis();

  /// Zoom respecto al centro del área visible, sin dejar huecos fuera del plano.
  void _zoomBy(double factor, Size viewport) {
    if (viewport.isEmpty) return;
    final current = _scale;
    final target = (current * factor)
        .clamp(CampusPlanViewer.minScale, CampusPlanViewer.maxScale)
        .toDouble();
    final f = target / current;
    final m = _transform.value;
    final center = viewport.center(Offset.zero);
    final tx = (center.dx - (center.dx - m.entry(0, 3)) * f)
        .clamp(viewport.width * (1 - target), 0.0)
        .toDouble();
    final ty = (center.dy - (center.dy - m.entry(1, 3)) * f)
        .clamp(viewport.height * (1 - target), 0.0)
        .toDouble();
    _transform.value = Matrix4.identity()
      ..setEntry(0, 0, target)
      ..setEntry(1, 1, target)
      ..setEntry(0, 3, tx)
      ..setEntry(1, 3, ty);
  }

  void _reset() => _transform.value = Matrix4.identity();

  /// Tamaño del área del plano en el último dibujo (para centrar el zoom).
  Size _viewport = Size.zero;

  @override
  Widget build(BuildContext context) {
    final scale = _scale;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = CampusPlanViewer.usesSideControls(constraints.biggest);
        // Los controles van fuera del plano: no tapan marcadores ni zonas táctiles.
        final controls = MapZoomControls(
          scale: scale,
          axis: side ? Axis.vertical : Axis.horizontal,
          canZoomIn: scale < CampusPlanViewer.maxScale - 1e-6,
          canZoomOut: scale > CampusPlanViewer.minScale + 1e-6,
          onZoomIn: () => _zoomBy(CampusPlanViewer.zoomStep, _viewport),
          onZoomOut: () => _zoomBy(1 / CampusPlanViewer.zoomStep, _viewport),
          onReset: _reset,
          markersVisible: widget.view.navigationOnly ? null : widget.markersVisible,
          onToggleMarkers: widget.view.navigationOnly ? null : widget.onToggleMarkers,
        );
        return side
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[Expanded(child: _buildPlanArea(context)), controls],
              )
            : Column(children: <Widget>[Expanded(child: _buildPlanArea(context)), controls]);
      },
    );
  }

  Widget _buildPlanArea(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = constraints.biggest;
        _viewport = viewport;
        final layout = PlanLayout.fit(
          viewport,
          widget.view.viewBox,
          padding: CampusPlanViewer.padding,
        );
        final matrix = _transform.value;
        final markerScale = CampusPlanViewer.markerScaleFor(layout.canvas.size);
        _programarEnfoque(viewport, layout);
        // El seleccionado se dibuja al final para quedar encima.
        final ordered = <Place>[
          ...widget.places.where((p) => p.id != widget.selectedPlaceId),
          ...widget.places.where((p) => p.id == widget.selectedPlaceId),
        ];
        final planBuilder = widget.planBuilder ?? CampusPlanViewer.svgPlanBuilder;

        return ClipRect(
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: InteractiveViewer(
                  key: const ValueKey<String>('map-interactive-viewer'),
                  transformationController: _transform,
                  minScale: CampusPlanViewer.minScale,
                  maxScale: CampusPlanViewer.maxScale,
                  child: SizedBox(
                    width: viewport.width,
                    height: viewport.height,
                    child: Stack(
                      children: <Widget>[
                        Positioned.fromRect(
                          rect: layout.canvas,
                          child: GestureDetector(
                            key: const ValueKey<String>('map-plan-canvas'),
                            behavior: HitTestBehavior.opaque,
                            onTapUp: widget.view.navigationOnly
                                ? (details) {
                                    final hotspot = hotspotAt(
                                      widget.view,
                                      layout.canvasToViewBox(details.localPosition),
                                    );
                                    if (hotspot != null) widget.onHotspotTap(hotspot);
                                  }
                                : null,
                            child: KeyedSubtree(
                              key: ValueKey<String>('map-plan-${widget.view.id}'),
                              child: planBuilder(context, widget.view),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.markersVisible)
                for (final place in ordered)
                  _marker(place, layout, matrix, markerScale),
            ],
          ),
        );
      },
    );
  }

  /// Aplica el enfoque pendiente cuando ya se conoce el tamaño del área.
  void _programarEnfoque(Size viewport, PlanLayout layout) {
    final token = widget.focusToken;
    final id = widget.focusPlaceId;
    if (token == _focusAplicado || id == null || viewport.isEmpty) return;
    Place? lugar;
    for (final p in widget.places) {
      if (p.id == id) lugar = p;
    }
    if (lugar == null) return;
    final destino = CampusPlanViewer.focusMatrix(
      viewport,
      layout.project(lugar.mapX!, lugar.mapY!),
    );
    _focusAplicado = token;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _transform.value = destino;
    });
  }

  Widget _marker(Place place, PlanLayout layout, Matrix4 matrix, double markerScale) {
    final selected = place.id == widget.selectedPlaceId;
    final tip = MatrixUtils.transformPoint(
      matrix,
      layout.project(place.mapX!, place.mapY!),
    );
    return Positioned(
      key: ValueKey<String>('map-marker-${place.qrCode}'),
      left: tip.dx - MapMarker.hitWidth / 2,
      top: tip.dy - MapMarker.height(selected: selected, scale: markerScale),
      child: MapMarker(
        label: place.name,
        color: widget.markerColor,
        selected: selected,
        scale: markerScale,
        onTap: () => widget.onPlaceTap(place),
      ),
    );
  }
}
