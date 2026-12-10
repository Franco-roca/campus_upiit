import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_initializer.dart';
import '../../../core/notifications/local_notification_service.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/date_formatter.dart';
import '../models/campus_event.dart';

/// Gestiona la consulta de actividades próximas, la suscripción en tiempo real
/// (`campus-events-changes`) y el disparo de notificaciones locales.
class EventsController extends ChangeNotifier {
  EventsController({
    required this.preferences,
  });

  final AppPreferencesController preferences;

  List<CampusEvent> _events = <CampusEvent>[];
  bool _loading = false;
  String? _errorMessage;
  int _unreadCount = 0;

  RealtimeChannel? _eventsChannel;
  final Set<String> _notifiedEventIds = <String>{};

  List<CampusEvent> get events => List<CampusEvent>.unmodifiable(_events);
  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;
  int get unreadCount => _unreadCount;
  bool get hasUnread => _unreadCount > 0;

  CampusEvent? findById(String id) {
    for (final item in _events) {
      if (item.id == id) return item;
    }
    return null;
  }

  /// Carga los eventos iniciales y activa la escucha Realtime para la sesión actual.
  Future<void> startForAuthenticatedSession() async {
    await refresh();
    _subscribeRealtime();
  }

  /// Cancela la suscripción Realtime y limpia el estado al cerrar sesión.
  Future<void> stopAndClear() async {
    final channel = _eventsChannel;
    _eventsChannel = null;

    if (channel != null && SupabaseInitializer.isReady) {
      try {
        await SupabaseInitializer.client.removeChannel(channel);
      } catch (_) {}
    }

    _events = <CampusEvent>[];
    _unreadCount = 0;
    _errorMessage = null;
    _notifiedEventIds.clear();
    notifyListeners();
  }

  void markAllAsSeen() {
    if (_unreadCount == 0) return;
    _unreadCount = 0;
    notifyListeners();
  }

  Future<void> refresh({bool silent = false}) async {
    if (!silent) {
      _loading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 180));
        _events = _buildSampleCampusEvents();
        for (final event in _events) {
          _notifiedEventIds.add(event.id);
        }
        _errorMessage = null;
        return;
      }

      final supabase = SupabaseInitializer.client;
      final rows = await supabase
          .from('events')
          .select('''
            id,
            title,
            description,
            place_id,
            start_date,
            end_date,
            image_url,
            active,
            created_at,
            places (
              id,
              name,
              zone,
              building,
              floor
            )
          ''')
          .eq('active', true)
          .order('start_date', ascending: true);

      final now = DateTime.now();
      final parsed = (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(CampusEvent.fromMap)
          .where((event) => event.isOngoingOrUpcoming(now))
          .toList();

      // En la primera carga registramos los IDs existentes para notificar solo los nuevos.
      if (_events.isEmpty && _notifiedEventIds.isEmpty) {
        for (final event in parsed) {
          _notifiedEventIds.add(event.id);
        }
      }

      _events = parsed;
      _errorMessage = null;
    } catch (_) {
      _errorMessage =
          'No se pudieron cargar las actividades del campus. Desliza para reintentar.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void _subscribeRealtime() {
    if (!SupabaseInitializer.isReady || _eventsChannel != null) return;

    final supabase = SupabaseInitializer.client;
    _eventsChannel = supabase
        .channel('campus-events-changes')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'events',
          callback: (PostgresChangePayload payload) async {
            final previousIds = Set<String>.from(_notifiedEventIds);
            await refresh(silent: true);

            if (payload.eventType == PostgresChangeEvent.insert ||
                payload.eventType == PostgresChangeEvent.update) {
              for (final event in _events) {
                if (!previousIds.contains(event.id)) {
                  _notifiedEventIds.add(event.id);
                  _unreadCount += 1;
                  notifyListeners();

                  if (preferences.notificationsEnabled) {
                    final schedule = CampusDateFormatter.formatEventSchedule(
                      event.startDate,
                      event.endDate,
                    );
                    await LocalNotificationService.instance
                        .showEventNotification(
                          eventId: event.id,
                          title: event.title,
                          body: '$schedule · ${event.formattedLocation}',
                        );
                  }
                }
              }
            }
          },
        )
        .subscribe();
  }

  List<CampusEvent> _buildSampleCampusEvents() {
    final now = DateTime.now();
    final todayBase = DateTime(now.year, now.month, now.day);

    return <CampusEvent>[
      CampusEvent(
        id: 'evt-upiit-01',
        title: 'Recorrido guiado de bienvenida por laboratorios',
        description:
            'Punto de reunión en la recepción del edificio principal para conocer los laboratorios de electrónica, física, química y biología de planta baja.',
        placeName: 'Lobby',
        placeZone: 'edificio_principal',
        placeBuilding: 'principal',
        placeFloor: 0,
        startDate: todayBase.add(const Duration(hours: 11)),
        endDate: todayBase.add(const Duration(hours: 12, minutes: 30)),
        active: true,
        createdAt: now,
      ),
      CampusEvent(
        id: 'evt-upiit-02',
        title: 'Demostración abierta de prototipos embebidos',
        description:
            'Presentación de proyectos estudiantiles de instrumentación y sistemas digitales con acceso libre para visitantes de la comunidad politécnica.',
        placeName: 'Laboratorio de electrónica',
        placeZone: 'edificio_principal',
        placeBuilding: 'principal',
        placeFloor: 0,
        startDate: todayBase.add(const Duration(days: 1, hours: 13)),
        endDate: todayBase.add(const Duration(days: 1, hours: 15)),
        active: true,
        createdAt: now,
      ),
      CampusEvent(
        id: 'evt-upiit-03',
        title: 'Taller introductorio de desarrollo y cómputo aplicado',
        description:
            'Sesión práctica abierta en el primer nivel del edificio principal. Cupo sujeto a disponibilidad de equipos en sala.',
        placeName: 'Laboratorio de cómputo 1',
        placeZone: 'edificio_principal',
        placeBuilding: 'principal',
        placeFloor: 1,
        startDate: todayBase.add(const Duration(days: 3, hours: 10)),
        endDate: todayBase.add(const Duration(days: 3, hours: 12)),
        active: true,
        createdAt: now,
      ),
    ];
  }
}
