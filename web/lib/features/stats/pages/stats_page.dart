import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/status_banner.dart';
import '../../places/models/campus_place.dart';
import '../services/stats_controller.dart';

/// Estadísticas de visitas del periodo elegido (RPC `admin_visit_stats`).
class StatsPage extends StatelessWidget {
  const StatsPage({
    super.key,
    required this.statsController,
  });

  final StatsController statsController;

  static String _day(DateTime d) =>
      CampusDateFormatter.formatShortDate(DateTime(d.year, d.month, d.day));

  static const Map<String, String> _methodLabels = <String, String>{
    'qr': 'Por código QR',
    'map': 'Desde el mapa',
    'ar': 'Desde AR',
  };

  Future<void> _pickRange(BuildContext context) async {
    final c = statsController;
    final today = c.today;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 5),
      lastDate: DateTime(today.year, today.month, today.day),
      initialDateRange: DateTimeRange(
        start: DateTime(c.period.from.year, c.period.from.month, c.period.from.day),
        end: DateTime(c.period.lastDay.year, c.period.lastDay.month, c.period.lastDay.day),
      ),
      helpText: 'Periodo (máximo ${StatsPeriod.maxDays} días)',
    );
    if (picked != null) await c.selectRange(picked.start, picked.end);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: statsController,
      builder: (context, _) {
        final c = statsController;
        final period = c.period;
        final stats = c.stats;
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
                      'Recorridos por código QR, mapa interactivo y realidad aumentada, calculados en el servidor.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: c.isLoading ? null : () => c.refresh(),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Actualizar'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                for (final days in StatsController.presets)
                  ChoiceChip(
                    key: ValueKey<String>('stats-preset-$days'),
                    label: Text('$days días'),
                    selected: period.presetDays == days,
                    onSelected: c.isLoading ? null : (_) => c.selectPreset(days),
                  ),
                ChoiceChip(
                  key: const ValueKey<String>('stats-custom'),
                  avatar: const Icon(Icons.date_range, size: 16),
                  label: const Text('Personalizado'),
                  selected: period.presetDays == null,
                  onSelected: c.isLoading ? null : (_) => _pickRange(context),
                ),
                Text(
                  '${_day(period.from)} – ${_day(period.lastDay)} · ${period.days} '
                  '${period.days == 1 ? 'día' : 'días'} · hora del centro de México',
                  key: const ValueKey<String>('stats-period'),
                  style: textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (c.isDemo) ...<Widget>[
              const StatusBanner(
                key: ValueKey<String>('stats-demo'),
                title: 'Modo demostración',
                message:
                    'Las estadísticas solo se calculan con Supabase conectado. No se muestran cifras simuladas ni se mezclan con datos reales.',
              ),
              const SizedBox(height: 14),
            ],
            if (c.errorMessage != null) ...<Widget>[
              StatusBanner(
                key: const ValueKey<String>('stats-error'),
                message: c.errorMessage!,
                tone: BannerTone.danger,
                action: TextButton(
                  key: const ValueKey<String>('stats-retry'),
                  onPressed: c.isLoading ? null : () => c.refresh(),
                  child: const Text('Reintentar'),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (c.isLoading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (stats == null)
              const Spacer()
            else
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (stats.totalVisits == 0)
                        _Section(
                          key: const ValueKey<String>('stats-empty'),
                          title: 'Sin visitas en este periodo',
                          child: Text(
                            'No hay visitas registradas entre ${_day(period.from)} y ${_day(period.lastDay)}.',
                            style: textTheme.bodyMedium,
                          ),
                        )
                      else ...<Widget>[
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: <Widget>[
                            _MetricTile(
                              palette: palette,
                              label: 'Visitas totales',
                              value: '${stats.totalVisits}',
                            ),
                            _MetricTile(
                              palette: palette,
                              label: 'Visitantes únicos',
                              value: '${stats.uniqueVisitors}',
                            ),
                            // Orden fijo qr, map, ar; después los desconocidos.
                            for (final m in <String>[...VisitStats.knownMethods, ...stats.unknownMethods.keys])
                              _MetricTile(
                                palette: palette,
                                label: _methodLabels[m] ?? 'Método «$m»',
                                value: '${stats.byMethod[m]}',
                              ),
                            if (stats.inactivePlaceVisits > 0)
                              _MetricTile(
                                palette: palette,
                                label: 'A instalaciones hoy inactivas',
                                value: '${stats.inactivePlaceVisits}',
                              ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        _Section(
                          title: 'Lugares más visitados',
                          child: Column(
                            children: <Widget>[
                              for (final p in stats.topPlaces)
                                _BarRow(
                                  label: p.active ? p.placeName : '${p.placeName} (inactiva)',
                                  count: p.count,
                                  total: stats.totalVisits,
                                ),
                            ],
                          ),
                        ),
                        _Section(
                          title: 'Visitas por zona',
                          child: Column(
                            children: <Widget>[
                              for (final z in stats.byZone)
                                _BarRow(
                                  label: CampusPlace.zoneLabel(z.zone),
                                  count: z.visits,
                                  total: stats.totalVisits,
                                ),
                            ],
                          ),
                        ),
                        _Section(
                          title: 'Evolución diaria',
                          child: _DailyChart(days: stats.byDay, label: _day),
                        ),
                      ],
                      _Section(
                        key: const ValueKey<String>('stats-unvisited'),
                        title:
                            'Instalaciones activas sin visitas (${stats.unvisitedActivePlaces.length})',
                        child: stats.unvisitedActivePlaces.isEmpty
                            ? Text('Todas las instalaciones activas recibieron visitas.',
                                style: textTheme.bodyMedium)
                            : Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: <Widget>[
                                  for (final p in stats.unvisitedActivePlaces)
                                    Chip(label: Text(p.name)),
                                ],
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

class _Section extends StatelessWidget {
  const _Section({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({required this.label, required this.count, required this.total});
  final String label;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final ratio = total > 0 ? count / total : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(child: Text(label, style: textTheme.titleSmall)),
              Text('$count ${count == 1 ? 'visita' : 'visitas'}', style: textTheme.bodySmall),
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
  }
}

/// Barras por día (incluidos los días sin visitas), sin dependencias nuevas.
class _DailyChart extends StatelessWidget {
  const _DailyChart({required this.days, required this.label});
  final List<({DateTime date, int visits})> days;
  final String Function(DateTime) label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final max = days.fold<int>(0, (m, d) => math.max(m, d.visits));
    return Semantics(
      label: 'Evolución diaria: ${days.length} días, máximo $max visitas en un día',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('Máximo: $max por día', style: textTheme.bodySmall),
          const SizedBox(height: 8),
          SizedBox(
            height: 120,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (final d in days)
                  Expanded(
                    child: Tooltip(
                      message: '${label(d.date)}: ${d.visits}',
                      child: Container(
                        margin: EdgeInsets.symmetric(horizontal: days.length > 60 ? 0 : 1),
                        height: max == 0 ? 1 : math.max(d.visits == 0 ? 1.0 : 2.0, 120 * d.visits / max),
                        color: d.visits == 0 ? palette.subtleFill : palette.brandAccent,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(label(days.first.date), style: textTheme.bodySmall),
              Text(label(days.last.date), style: textTheme.bodySmall),
            ],
          ),
        ],
      ),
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
