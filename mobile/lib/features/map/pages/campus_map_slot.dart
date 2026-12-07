import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Punto de entrada aislado para el plano interactivo del campus (Sprint 3).
///
/// Aquí se integrará el `InteractiveViewer` con coordenadas normalizadas
/// (`map_x`, `map_y`) y cambio entre zonas y niveles.
class CampusMapSlot extends StatefulWidget {
  const CampusMapSlot({super.key});

  @override
  State<CampusMapSlot> createState() => _CampusMapSlotState();
}

class _CampusMapSlotState extends State<CampusMapSlot> {
  int _selectedLevel = 0;

  static const List<String> _levels = <String>[
    'Planta baja',
    'Planta alta',
    'Exterior y patio',
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: List<Widget>.generate(_levels.length, (index) {
              final selected = _selectedLevel == index;
              return Padding(
                padding: EdgeInsets.only(right: index == _levels.length - 1 ? 0 : 8),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => _selectedLevel = index),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? palette.primaryActionBg
                          : palette.subtleFill,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _levels[index],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected
                            ? palette.primaryActionFg
                            : palette.textPrimary,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        Divider(height: 1, color: palette.border),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    Icons.map_outlined,
                    size: 40,
                    color: palette.textMuted,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Plano de ${_levels[_selectedLevel].toLowerCase()}',
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Selecciona una planta para ubicar laboratorios, accesos, salas administrativas y áreas comunes.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
