import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Controles del plano (zoom y visibilidad de marcadores), siempre fuera del
/// área del plano para no tapar marcadores ni zonas táctiles:
/// - [Axis.horizontal]: franja compacta bajo el visor;
/// - [Axis.vertical]: rejilla de 3 × 2 botones a la derecha, para pantallas
///   bajas (teléfono en horizontal). Cabe desde 80 dp de alto y, si el espacio
///   fuera aún menor, se reduce entera en lugar de recortar botones.
class MapZoomControls extends StatelessWidget {
  const MapZoomControls({
    super.key,
    required this.scale,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onReset,
    required this.canZoomIn,
    required this.canZoomOut,
    this.axis = Axis.horizontal,
    this.markersVisible,
    this.onToggleMarkers,
  });

  /// Lado de cada botón (área táctil) y alto de la franja horizontal.
  static const double thickness = 40;

  /// Ancho de la rejilla lateral: 3 botones más el borde izquierdo de 1 dp.
  static const double sideWidth = thickness * 3 + 1;

  final double scale;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onReset;
  final bool canZoomIn;
  final bool canZoomOut;
  final Axis axis;

  /// Si es null no se muestra el control de marcadores (mapa general).
  final bool? markersVisible;
  final VoidCallback? onToggleMarkers;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    Widget button({
      required Key key,
      required IconData icon,
      required String tooltip,
      required VoidCallback? onPressed,
    }) {
      return IconButton(
        key: key,
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        color: palette.textPrimary,
        disabledColor: palette.textMuted,
        visualDensity: VisualDensity.compact,
        constraints: const BoxConstraints.tightFor(width: thickness, height: thickness),
        padding: EdgeInsets.zero,
      );
    }

    final zoomOut = button(
      key: const ValueKey<String>('map-zoom-out'),
      icon: Icons.remove_rounded,
      tooltip: 'Alejar',
      onPressed: canZoomOut ? onZoomOut : null,
    );
    final zoomIn = button(
      key: const ValueKey<String>('map-zoom-in'),
      icon: Icons.add_rounded,
      tooltip: 'Acercar',
      onPressed: canZoomIn ? onZoomIn : null,
    );
    final level = Text(
      '${(scale * 100).round()} %',
      key: const ValueKey<String>('map-zoom-level'),
      textAlign: TextAlign.center,
      maxLines: 1,
      style: textTheme.labelSmall?.copyWith(color: palette.textSecondary),
    );
    final visibles = markersVisible;
    final toggle = visibles == null
        ? null
        : button(
            key: const ValueKey<String>('map-markers-toggle'),
            icon: visibles ? Icons.location_on_outlined : Icons.location_off_outlined,
            tooltip: visibles ? 'Ocultar marcadores' : 'Mostrar marcadores',
            onPressed: onToggleMarkers,
          );

    if (axis == Axis.vertical) {
      final reset = button(
        key: const ValueKey<String>('map-zoom-reset'),
        icon: Icons.fit_screen_outlined,
        tooltip: 'Plano completo',
        onPressed: onReset,
      );
      return Container(
        key: const ValueKey<String>('map-zoom-bar'),
        width: sideWidth,
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border(left: BorderSide(color: palette.border)),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  zoomOut,
                  SizedBox(width: thickness, child: FittedBox(fit: BoxFit.scaleDown, child: level)),
                  zoomIn,
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  reset,
                  toggle ?? const SizedBox(width: thickness, height: thickness),
                  const SizedBox(width: thickness, height: thickness),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      key: const ValueKey<String>('map-zoom-bar'),
      height: thickness,
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.border)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: <Widget>[
          zoomOut,
          SizedBox(width: 48, child: level),
          zoomIn,
          ?toggle,
          // Ocupa el espacio restante; en pantallas muy estrechas la etiqueta se
          // recorta y queda el icono.
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const ValueKey<String>('map-zoom-reset'),
                onPressed: onReset,
                icon: const Icon(Icons.fit_screen_outlined, size: 18),
                label: const Text(
                  'Plano completo',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: TextButton.styleFrom(
                  foregroundColor: palette.textPrimary,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
