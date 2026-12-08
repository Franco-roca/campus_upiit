import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Punto de entrada aislado para el historial de visitas (`public.visits`, Sprint 3).
class VisitHistoryPage extends StatelessWidget {
  const VisitHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial de visitas'),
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
                Icons.history_rounded,
                size: 38,
                color: palette.textMuted,
              ),
              const SizedBox(height: 14),
              Text(
                'Sin visitas registradas',
                textAlign: TextAlign.center,
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Los puntos del campus que escanees o explores durante tu recorrido aparecerán ordenados cronológicamente aquí.',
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
