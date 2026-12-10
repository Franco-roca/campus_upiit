import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../services/events_controller.dart';
import '../widgets/event_card.dart';
import '../widgets/event_detail_sheet.dart';

/// Vista reutilizable de cartelera de eventos próximos (se integra tanto en el
/// filtro de `Explorar` como en la bandeja superior de avisos).
class EventsFeedView extends StatelessWidget {
  const EventsFeedView({
    super.key,
    required this.controller,
  });

  final EventsController controller;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.isLoading && controller.events.isEmpty) {
          return Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: palette.textPrimary,
              ),
            ),
          );
        }

        if (controller.errorMessage != null && controller.events.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.wifi_off_rounded,
                    size: 32,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    controller.errorMessage!,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: controller.refresh,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(140, 40),
                    ),
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        }

        if (controller.events.isEmpty) {
          return RefreshIndicator(
            color: palette.textPrimary,
            backgroundColor: palette.elevatedSurface,
            onRefresh: controller.refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 64),
              children: <Widget>[
                Icon(
                  Icons.event_available_outlined,
                  size: 36,
                  color: palette.textMuted,
                ),
                const SizedBox(height: 14),
                Text(
                  'Sin actividades programadas',
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                Text(
                  'Cuando se publiquen nuevas charlas, recorridos o eventos culturales en el campus aparecerán aquí.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          color: palette.textPrimary,
          backgroundColor: palette.elevatedSurface,
          onRefresh: controller.refresh,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: controller.events.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final event = controller.events[index];
              return EventCard(
                event: event,
                onTap: () => EventDetailSheet.show(context, event),
              );
            },
          ),
        );
      },
    );
  }
}

/// Pantalla abierta desde el ícono de campana en la barra superior.
class EventsCenterPage extends StatefulWidget {
  const EventsCenterPage({
    super.key,
    required this.controller,
  });

  final EventsController controller;

  @override
  State<EventsCenterPage> createState() => _EventsCenterPageState();
}

class _EventsCenterPageState extends State<EventsCenterPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.markAllAsSeen();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Actividades y avisos'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.border),
        ),
      ),
      body: EventsFeedView(controller: widget.controller),
    );
  }
}
