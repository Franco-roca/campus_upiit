import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Controles de zoom fuera del área del plano, para no tapar marcadores ni
/// zonas táctiles en pantallas pequeñas:
/// - [Axis.horizontal]: franja compacta bajo el visor (alejar, nivel, acercar
///   y plano completo);
/// - [Axis.vertical]: columna estrecha a la derecha, para teléfonos en horizontal.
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
  });

  /// Alto de la franja horizontal y ancho de la columna vertical.
  static const double thickness = 40;

  final double scale;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onReset;
  final bool canZoomIn;
  final bool canZoomOut;
  final Axis axis;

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

    if (axis == Axis.vertical) {
      return Container(
        key: const ValueKey<String>('map-zoom-bar'),
        width: thickness,
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border(left: BorderSide(color: palette.border)),
        ),
        child: SingleChildScrollView(
          child: Column(
            children: <Widget>[
              zoomIn,
              SizedBox(width: thickness, child: FittedBox(fit: BoxFit.scaleDown, child: level)),
              zoomOut,
              button(
                key: const ValueKey<String>('map-zoom-reset'),
                icon: Icons.fit_screen_outlined,
                tooltip: 'Plano completo',
                onPressed: onReset,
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
          SizedBox(width: 52, child: level),
          zoomIn,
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
