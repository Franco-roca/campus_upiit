import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/status_banner.dart';
import '../services/stats_controller.dart';

/// Espacio de Estadísticas del Panel Web preparado para el Sprint 3
/// (consultando `public.visits` cuando existan registros de QR, Mapa y AR).
class StatsPage extends StatelessWidget {
  const StatsPage({
    super.key,
    required this.statsController,
  });

  final StatsController statsController;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: statsController,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Estadísticas de visitas', style: textTheme.titleLarge),
                    Text(
                      'Métricas de recorrido por código QR, mapa interactivo y realidad aumentada.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: statsController.isLoading
                      ? null
                      : () => statsController.refresh(),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Actualizar'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (statsController.errorMessage != null) ...<Widget>[
              StatusBanner(
                message: statsController.errorMessage!,
                tone: BannerTone.danger,
              ),
              const SizedBox(height: 14),
            ],
            if (statsController.isLoading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (statsController.totalVisits == 0)
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.bar_chart_rounded,
                              size: 40,
                              color: palette.brandAccent,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Sin visitas registradas todavía',
                              style: textTheme.titleMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Este módulo está conectado a la tabla public.visits. En cuanto el equipo de Sprint 3 integre el escáner QR y el registro de visitas, aquí aparecerán los lugares más visitados, métricas por zona y distribución por método (QR, Mapa y AR).',
                              style: textTheme.bodyMedium,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: <Widget>[
                          _MetricTile(
                            palette: palette,
                            label: 'Visitas totales',
                            value: '${statsController.totalVisits}',
                          ),
                          _MetricTile(
                            palette: palette,
                            label: 'Por código QR',
                            value: '${statsController.visitsByMethod['qr'] ?? 0}',
                          ),
                          _MetricTile(
                            palette: palette,
                            label: 'Desde el mapa',
                            value:
                                '${statsController.visitsByMethod['map'] ?? 0}',
                          ),
                          _MetricTile(
                            palette: palette,
                            label: 'Desde AR',
                            value: '${statsController.visitsByMethod['ar'] ?? 0}',
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Lugares más visitados',
                                style: textTheme.titleMedium,
                              ),
                              const SizedBox(height: 12),
                              ...statsController.topPlaces.map((item) {
                                final ratio = statsController.totalVisits > 0
                                    ? item.count / statsController.totalVisits
                                    : 0.0;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          Expanded(
                                            child: Text(
                                              item.placeName,
                                              style: textTheme.titleSmall,
                                            ),
                                          ),
                                          Text(
                                            '${item.count} visitas',
                                            style: textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(4),
                                        child: LinearProgressIndicator(
                                          value: ratio.clamp(0.0, 1.0),
                                          minHeight: 8,
                                          backgroundColor: palette.subtleFill,
                                          color: palette.brandAccent,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.palette,
    required this.label,
    required this.value,
  });

  final AppPalette palette;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      width: 210,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: textTheme.bodySmall),
          const SizedBox(height: 6),
          Text(value, style: textTheme.headlineMedium),
        ],
      ),
    );
  }
}
