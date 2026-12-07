import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Punto de entrada aislado para el catálogo de instalaciones (Persona 3).
///
/// Reemplaza el cuerpo de este widget por la lista conectada a `public.places`
/// y suscripción Realtime sin necesidad de modificar `AppShell` ni `ExplorePage`.
class PlacesCatalogSlot extends StatelessWidget {
  const PlacesCatalogSlot({super.key});

  static const List<_ZoneOverview> _zones = <_ZoneOverview>[
    _ZoneOverview(
      title: 'Edificio principal · Planta baja',
      subtitle:
          'Acceso, recepción, laboratorios de electrónica, física, química, biología y servicios.',
      icon: Icons.domain_outlined,
    ),
    _ZoneOverview(
      title: 'Edificio principal · Planta alta',
      subtitle:
          'Ventanillas de atención, laboratorios de cómputo 1 al 3, sala docente y sanitarios.',
      icon: Icons.layers_outlined,
    ),
    _ZoneOverview(
      title: 'Zona exterior',
      subtitle: 'Entrada principal, estacionamiento y explanada central.',
      icon: Icons.park_outlined,
    ),
    _ZoneOverview(
      title: 'Patio de maniobras',
      subtitle: 'Aulas académicas, pasillos de circulación y patio abierto.',
      icon: Icons.apartment_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Áreas del campus',
            style: textTheme.titleMedium,
          ),
        ),
        ...List<Widget>.generate(_zones.length, (index) {
          final item = _zones[index];
          return Padding(
            padding: EdgeInsets.only(bottom: index == _zones.length - 1 ? 0 : 10),
            child: Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: palette.subtleFill,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      item.icon,
                      size: 20,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(item.title, style: textTheme.titleSmall),
                        const SizedBox(height: 4),
                        Text(item.subtitle, style: textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _ZoneOverview {
  const _ZoneOverview({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;
}
