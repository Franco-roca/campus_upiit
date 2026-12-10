import 'dart:math' as math;
import 'dart:ui';

import 'campus_map_views.dart';

/// Rectángulo donde se dibuja el plano completo (todo su viewBox, con márgenes)
/// dentro del área disponible, conservando la relación de aspecto.
///
/// Todas las conversiones entre coordenadas normalizadas, unidades del viewBox
/// y píxeles pasan por aquí, para que plano, marcadores y zonas táctiles usen
/// exactamente el mismo sistema.
class PlanLayout {
  const PlanLayout({required this.canvas, required this.viewBox});

  /// Ajusta el viewBox completo dentro de [viewport] dejando [padding] alrededor.
  factory PlanLayout.fit(
    Size viewport,
    CampusMapViewBox viewBox, {
    double padding = 0,
  }) {
    final availableWidth = math.max(0.0, viewport.width - 2 * padding);
    final availableHeight = math.max(0.0, viewport.height - 2 * padding);
    final scale = math.min(
      availableWidth / viewBox.width,
      availableHeight / viewBox.height,
    );
    final width = viewBox.width * scale;
    final height = viewBox.height * scale;
    return PlanLayout(
      canvas: Rect.fromLTWH(
        (viewport.width - width) / 2,
        (viewport.height - height) / 2,
        width,
        height,
      ),
      viewBox: viewBox,
    );
  }

  /// Área del plano en el sistema del área disponible.
  final Rect canvas;
  final CampusMapViewBox viewBox;

  /// Píxeles por unidad del viewBox.
  double get scale => canvas.width / viewBox.width;

  /// Proyecta coordenadas normalizadas (`map_x`, `map_y`) al área disponible.
  Offset project(double mapX, double mapY) => Offset(
        canvas.left + mapX * canvas.width,
        canvas.top + mapY * canvas.height,
      );

  /// Convierte un punto relativo a la esquina del plano en unidades del viewBox.
  Offset canvasToViewBox(Offset local) => Offset(
        viewBox.x + local.dx / canvas.width * viewBox.width,
        viewBox.y + local.dy / canvas.height * viewBox.height,
      );
}

/// Zona táctil del mapa general que contiene [viewBoxPoint], o null.
/// Las zonas vienen ordenadas de menor a mayor: las pequeñas tienen prioridad.
CampusMapHotspot? hotspotAt(CampusMapView view, Offset viewBoxPoint) {
  for (final hotspot in view.hotspots) {
    if (hotspot.contains(viewBoxPoint.dx, viewBoxPoint.dy)) return hotspot;
  }
  return null;
}
