import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../catalog/models/place.dart';
import '../../catalog/pages/place_detail_page.dart';
import '../../catalog/services/places_controller.dart';
import '../../catalog/widgets/place_widgets.dart';
import '../data/demo_visit_repository.dart';
import '../models/visit.dart';
import '../services/visits_controller.dart';

/// Historial de visitas del usuario de la sesión (`Tú → Historial de visitas`).
///
/// Usa la instancia compartida de [VisitsController] (no la crea ni la
/// destruye) y el [PlacesController] del catálogo para abrir la ficha.
/// [visitsController] es `null` en modo conectado mientras no exista
/// `SupabaseVisitRepository`.
class VisitHistoryPage extends StatefulWidget {
  const VisitHistoryPage({
    super.key,
    required this.visitsController,
    required this.placesController,
  });

  final VisitsController? visitsController;
  final PlacesController placesController;

  @override
  State<VisitHistoryPage> createState() => _VisitHistoryPageState();
}

class _VisitHistoryPageState extends State<VisitHistoryPage> {
  late final Listenable _changes = Listenable.merge(<Listenable?>[
    widget.visitsController,
    widget.placesController,
  ]);

  @override
  void initState() {
    super.initState();
    // Una consulta por apertura: trae lo registrado desde la última vez.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.visitsController?.loadHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final visits = widget.visitsController;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial de visitas'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.border),
        ),
      ),
      body: visits == null
          ? ListView(
              children: const <Widget>[
                CatalogMessage(
                  key: ValueKey<String>('visits-unavailable'),
                  icon: Icons.cloud_off_outlined,
                  title: 'Historial no disponible todavía',
                  message: 'El registro de visitas con tu cuenta aún no está habilitado en esta versión. Tus lecturas de QR no se están guardando.',
                ),
              ],
            )
          : ListenableBuilder(
              listenable: _changes,
              builder: (context, _) => _content(context, visits),
            ),
    );
  }

  Widget _content(BuildContext context, VisitsController visits) {
    final palette = context.palette;
    final history = visits.history;
    final demo = visits.repository is DemoVisitRepository;

    if (!visits.hasLoaded || (visits.isLoading && history.isEmpty)) {
      return const CatalogLoader();
    }

    Widget content;
    if (history.isEmpty && visits.historyError != null) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: <Widget>[
          CatalogMessage(
            icon: Icons.wifi_off_rounded,
            title: 'No pudimos cargar tu historial',
            message: visits.historyError!,
            actionLabel: 'Reintentar',
            onAction: visits.retry,
          ),
        ],
      );
    } else if (history.isEmpty) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          if (demo) const _DemoNotice(),
          const CatalogMessage(
            icon: Icons.history_rounded,
            title: 'Sin visitas registradas',
            message: 'Los puntos del campus que escanees con la cámara aparecerán aquí, del más reciente al más antiguo.',
          ),
        ],
      );
    } else {
      final rows = _groupByLocalDay(history);
      content = ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: rows.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _Summary(demo: demo, count: history.length, hasMore: visits.hasMore);
          }
          if (index == rows.length + 1) return _Footer(visits: visits);
          final row = rows[index - 1];
          return row is Visit
              ? _VisitTile(
                  key: ValueKey<String>('visit-${row.id}'),
                  visit: row,
                  places: widget.placesController,
                )
              : _DayHeader(label: row as String);
        },
      );
    }

    return RefreshIndicator(
      color: palette.textPrimary,
      backgroundColor: palette.elevatedSurface,
      onRefresh: visits.loadHistory,
      child: content,
    );
  }

  /// Encabezados de día local intercalados; [history] ya viene en orden descendente.
  static List<Object> _groupByLocalDay(List<Visit> history) {
    final rows = <Object>[];
    DateTime? day;
    for (final visit in history) {
      final local = visit.visitedAtLocal;
      final current = DateTime(local.year, local.month, local.day);
      if (current != day) {
        day = current;
        rows.add(CampusDateFormatter.formatFullDate(local));
      }
      rows.add(visit);
    }
    return rows;
  }
}

IconData _methodIcon(VisitMethod method) => switch (method) {
  VisitMethod.qr => Icons.qr_code_scanner_rounded,
  VisitMethod.map => Icons.map_outlined,
  VisitMethod.ar => Icons.view_in_ar_outlined,
};

class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      key: const ValueKey<String>('visits-demo-notice'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.subtleFill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.science_outlined, size: 18, color: palette.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Datos de demostración: visitas simuladas que solo existen en este dispositivo y se borran al cerrar sesión.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.demo, required this.count, required this.hasMore});

  final bool demo;
  final int count;
  final bool hasMore;

  @override
  Widget build(BuildContext context) {
    // Con páginas pendientes, lo cargado no es el total histórico.
    final label = hasMore
        ? 'Mostrando las $count visitas más recientes'
        : count == 1
        ? '1 visita registrada'
        : '$count visitas registradas';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (demo) const _DemoNotice(),
        Text(
          label,
          key: const ValueKey<String>('visits-count'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(
        label,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: context.palette.textSecondary,
        ),
      ),
    );
  }
}

class _VisitTile extends StatelessWidget {
  const _VisitTile({super.key, required this.visit, required this.places});

  final Visit visit;
  final PlacesController places;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    // Siempre el catálogo compartido: nunca una consulta que eluda permisos.
    final Place? place = places.findById(visit.placeId);
    final available = place != null && place.active;
    // Sin catálogo fiable no se puede afirmar que la instalación ya no exista.
    final catalogPending = !available &&
        (!places.hasLoaded || places.isLoading || places.errorMessage != null);

    final title = available
        ? place.name
        : catalogPending
        ? (visit.place?.name ?? 'Instalación')
        : Visit.unavailablePlaceName;

    final VoidCallback? onTap = available
        ? () => PlaceDetailPage.open(context, controller: places, place: place)
        : catalogPending
        ? () => ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(
              content: Text('El catálogo de instalaciones todavía no está disponible. Inténtalo de nuevo en unos segundos.'),
            ),
          )
        : null;

    final leading = available
        ? PlaceThumbnail(place: place, size: 48)
        : Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: palette.subtleFill,
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Icon(
              catalogPending ? Icons.hourglass_empty_rounded : Icons.location_off_outlined,
              size: 20,
              color: palette.textMuted,
            ),
          );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: palette.border, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: <Widget>[
                leading,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleSmall?.copyWith(
                          color: available ? null : palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: <Widget>[
                          Icon(_methodIcon(visit.method), size: 14, color: palette.textSecondary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${visit.method.label} · ${CampusDateFormatter.formatTime(visit.visitedAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
                      ),
                      if (catalogPending) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          'Catálogo de instalaciones no disponible por ahora',
                          style: textTheme.bodySmall?.copyWith(color: palette.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
                if (onTap != null && available)
                  Icon(Icons.chevron_right_rounded, color: palette.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.visits});

  final VisitsController visits;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    final Widget child;
    if (visits.isLoadingMore) {
      child = const SizedBox(height: 40, child: CatalogLoader());
    } else if (visits.historyError != null) {
      child = Column(
        children: <Widget>[
          Text(
            visits.historyError!,
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: palette.dangerText),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const ValueKey<String>('visits-retry'),
            onPressed: visits.retry,
            child: const Text('Reintentar'),
          ),
        ],
      );
    } else if (visits.hasMore) {
      child = OutlinedButton(
        key: const ValueKey<String>('visits-load-more'),
        onPressed: visits.loadMore,
        child: const Text('Cargar más'),
      );
    } else {
      child = Text(
        'Fin del historial',
        key: const ValueKey<String>('visits-end'),
        style: textTheme.bodySmall?.copyWith(color: palette.textMuted),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Center(child: child),
    );
  }
}
