import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Punto de entrada aislado para la vista de lugares favoritos (`public.favorites`, Persona 3).
class SavedPlacesPage extends StatelessWidget {
  const SavedPlacesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lugares guardados'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.border),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.bookmark_border_rounded,
                size: 38,
                color: palette.textMuted,
              ),
              const SizedBox(height: 14),
              Text(
                'Aún no has guardado lugares',
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Marca laboratorios, aulas o puntos del recorrido para consultarlos rápidamente desde aquí.',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
