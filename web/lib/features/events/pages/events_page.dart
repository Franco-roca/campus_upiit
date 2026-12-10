import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/confirm_password_dialog.dart';
import '../../../core/widgets/status_banner.dart';
import '../../auth/services/admin_auth_controller.dart';
import '../../places/services/places_controller.dart';
import '../models/campus_event.dart';
import '../services/events_controller.dart';
import '../widgets/event_form_dialog.dart';

/// Página de administración (CRUD) de eventos del campus (`public.events`).
class EventsPage extends StatefulWidget {
  const EventsPage({
    super.key,
    required this.eventsController,
    required this.placesController,
    required this.authController,
  });

  final EventsController eventsController;
  final PlacesController placesController;
  final AdminAuthController authController;

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  String _search = '';
  String _filter = 'all'; // all | upcoming | active | inactive

  List<CampusEvent> _filtered(List<CampusEvent> source) {
    final q = _search.trim().toLowerCase();
    return source.where((e) {
      if (_filter == 'upcoming' && !e.isUpcoming) return false;
      if (_filter == 'active' && !e.active) return false;
      if (_filter == 'inactive' && e.active) return false;
      if (q.isNotEmpty) {
        final match = e.title.toLowerCase().contains(q) ||
            e.description.toLowerCase().contains(q) ||
            (e.placeName ?? '').toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _openCreate() async {
    final saved = await showEventFormDialog(
      context,
      eventsController: widget.eventsController,
      places: widget.placesController.places,
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Evento publicado correctamente.')),
      );
    }
  }

  Future<void> _openEdit(CampusEvent event) async {
    final saved = await showEventFormDialog(
      context,
      eventsController: widget.eventsController,
      places: widget.placesController.places,
      existing: event,
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Evento actualizado correctamente.')),
      );
    }
  }

  Future<void> _deleteEvent(CampusEvent event) async {
    final password = await showConfirmPasswordDialog(
      context,
      authController: widget.authController,
      title: 'Eliminar evento',
      description:
          'Estás por eliminar permanentemente "${event.title}". Ingresa tu contraseña para confirmar.',
      confirmLabel: 'Eliminar evento',
      destructive: true,
    );
    if (password == null) return;

    await widget.eventsController.deleteEventPermanently(event);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Evento eliminado.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: widget.eventsController,
      builder: (context, _) {
        final controller = widget.eventsController;
        final filtered = _filtered(controller.events);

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
                    Text('Eventos del campus', style: textTheme.titleLarge),
                    Text(
                      '${controller.events.length} eventos registrados',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
                Wrap(
                  spacing: 10,
                  children: <Widget>[
                    OutlinedButton.icon(
                      onPressed: controller.isLoading
                          ? null
                          : () => controller.refresh(),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Actualizar'),
                    ),
                    FilledButton.icon(
                      onPressed: controller.isSaving ? null : _openCreate,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Nuevo evento'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (controller.errorMessage != null) ...<Widget>[
              StatusBanner(
                message: controller.errorMessage!,
                tone: BannerTone.danger,
              ),
              const SizedBox(height: 14),
            ],
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.border),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                children: <Widget>[
                  SizedBox(
                    width: 280,
                    child: TextField(
                      onChanged: (v) => setState(() => _search = v),
                      decoration: const InputDecoration(
                        labelText: 'Buscar evento o lugar',
                        prefixIcon: Icon(Icons.search, size: 19),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 230,
                    child: DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _filter,
                      decoration: const InputDecoration(labelText: 'Mostrar'),
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem(value: 'all', child: Text('Todos')),
                        DropdownMenuItem(
                          value: 'upcoming',
                          child: Text(
                            'Próximos / vigentes',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'active',
                          child: Text('Activos'),
                        ),
                        DropdownMenuItem(
                          value: 'inactive',
                          child: Text('Inactivos'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _filter = v);
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (controller.isLoading && controller.events.isEmpty)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (filtered.isEmpty)
              Expanded(
                child: Center(
                  child: Text(
                    'No hay eventos que coincidan con el filtro seleccionado.',
                    style: textTheme.bodyMedium,
                  ),
                ),
              )
            else
              Expanded(
                child: ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final event = filtered[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        event.title,
                                        style: textTheme.titleMedium,
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${CampusDateFormatter.formatDateTime(event.startDate)}'
                                        '${event.endDate != null ? ' — ${CampusDateFormatter.formatDateTime(event.endDate!)}' : ''}'
                                        ' · ${event.placeName ?? 'Campus UPIIT'}',
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: event.active
                                        ? palette.successSurface
                                        : palette.dangerSurface,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    event.active ? 'Activo' : 'Inactivo',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: event.active
                                          ? palette.successText
                                          : palette.dangerText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(event.description, style: textTheme.bodyMedium),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: <Widget>[
                                OutlinedButton.icon(
                                  onPressed: () => _openEdit(event),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 36),
                                  ),
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Editar'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => controller
                                      .toggleEventActive(event, !event.active),
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 36),
                                  ),
                                  icon: Icon(
                                    event.active
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    size: 16,
                                  ),
                                  label: Text(
                                    event.active ? 'Desactivar' : 'Activar',
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Eliminar evento',
                                  onPressed: () => _deleteEvent(event),
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: palette.dangerText,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
