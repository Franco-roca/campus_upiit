import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Destino individual de la barra de navegación inferior anclada.
class AnchoredNavDestination {
  const AnchoredNavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Barra de navegación inferior anclada al borde del dispositivo (estilo YouTube).
///
/// Evita píldoras flotantes o indicadores ovalados saturados: utiliza un borde
/// superior de 1px, translucidez sobria y cambio de ícono delineado a sólido.
class AnchoredBottomNavBar extends StatelessWidget {
  const AnchoredBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.destinations,
    required this.onTap,
  });

  final int currentIndex;
  final List<AnchoredNavDestination> destinations;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.navBarBackground,
            border: Border(
              top: BorderSide(color: palette.border, width: 1),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 54,
              child: Row(
                children: List<Widget>.generate(destinations.length, (index) {
                  final item = destinations[index];
                  final selected = index == currentIndex;

                  return Expanded(
                    child: InkWell(
                      onTap: () => onTap(index),
                      splashColor: palette.textPrimary.withValues(alpha: 0.06),
                      highlightColor: Colors.transparent,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            selected ? item.selectedIcon : item.icon,
                            size: 24,
                            color: selected
                                ? palette.textPrimary
                                : palette.textSecondary,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: selected
                                  ? palette.textPrimary
                                  : palette.textSecondary,
                              letterSpacing: 0.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
