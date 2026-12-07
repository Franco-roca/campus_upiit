import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/supabase_initializer.dart';
import '../../../core/utils/validators.dart';
import '../../places/services/places_controller.dart';
import '../models/campus_event.dart';

class EventDraft {
  const EventDraft({
    required this.title,
    required this.description,
    required this.startDate,
    required this.active,
    this.endDate,
    this.placeId,
    this.placeName,
    this.imageFile,
    this.removeExistingImage = false,
  });

  final String title;
  final String description;
  final DateTime startDate;
  final DateTime? endDate;
  final String? placeId;
  final String? placeName;
  final PickedUploadFile? imageFile;
  final bool removeExistingImage;
  final bool active;
}

/// Controlador CRUD de `public.events` con subida de portada en `place-images/events/`
/// y sincronización en tiempo real (`campus-events-changes`).
class EventsController extends ChangeNotifier {
  static const Uuid _uuid = Uuid();

  List<CampusEvent> _events = <CampusEvent>[];
  bool _loading = false;
  bool _saving = false;
  bool _realtimeConnected = false;
  String? _errorMessage;
  RealtimeChannel? _channel;

  List<CampusEvent> get events => List<CampusEvent>.unmodifiable(_events);
  bool get isLoading => _loading;
  bool get isSaving => _saving;
  bool get isRealtimeConnected => _realtimeConnected;
  String? get errorMessage => _errorMessage;

  Future<void> start() async {
    await refresh();
    _subscribeRealtime();
  }

  Future<void> stopAndClear() async {
    final channel = _channel;
    _channel = null;
    _realtimeConnected = false;
    if (channel != null && SupabaseInitializer.isReady) {
      try {
        await SupabaseInitializer.client.removeChannel(channel);
      } catch (_) {}
    }
    _events = <CampusEvent>[];
    _errorMessage = null;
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
        if (_events.isEmpty) {
          _events = _buildDemoEvents();
        }
        _errorMessage = null;
        return;
      }

      final rows = await SupabaseInitializer.client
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
            created_by,
            created_at,
            places ( id, name )
          ''')
          .order('start_date', ascending: true);

      _events = (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(CampusEvent.fromMap)
          .toList();
      _errorMessage = null;
    } on PostgrestException catch (error) {
      _errorMessage = error.code == '42501'
          ? 'Permisos insuficientes para consultar los eventos.'
          : 'No se pudieron cargar los eventos desde Supabase.';
    } catch (_) {
      _errorMessage = 'Error de conexión al consultar eventos.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<CampusEvent> createEvent(EventDraft draft) async {
    if (draft.endDate != null && draft.endDate!.isBefore(draft.startDate)) {
      throw StateError(
        'La fecha de finalización no puede ser anterior a la fecha de inicio.',
      );
    }

    if (draft.imageFile != null) {
      final err = CampusValidators.validateImageFile(
        fileName: draft.imageFile!.name,
        bytes: draft.imageFile!.bytes,
      );
      if (err != null) throw StateError(err);
    }

    _saving = true;
    notifyListeners();

    String? uploadedImagePath;

    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 220));
        final id = _uuid.v4();
        final created = CampusEvent(
          id: id,
          title: draft.title.trim(),
          description: draft.description.trim(),
          startDate: draft.startDate,
          endDate: draft.endDate,
          placeId: draft.placeId,
          placeName: draft.placeName,
          imageUrl: draft.imageFile != null
              ? 'demo://place-images/events/$id/${draft.imageFile!.name}'
              : null,
          active: draft.active,
          createdAt: DateTime.now(),
        );
        _events = <CampusEvent>[..._events, created]
          ..sort((a, b) => a.startDate.compareTo(b.startDate));
        return created;
      }

      final supabase = SupabaseInitializer.client;
      final user = supabase.auth.currentUser;
      if (user == null) {
        throw StateError('Sesión no autenticada.');
      }

      final eventId = _uuid.v4();
      String? imageUrl;

      if (draft.imageFile != null) {
        final uploaded = await _uploadEventImage(eventId, draft.imageFile!);
        uploadedImagePath = uploaded.$1;
        imageUrl = uploaded.$2;
      }

      final row = await supabase
          .from('events')
          .insert(<String, dynamic>{
            'id': eventId,
            'title': draft.title.trim(),
            'description': draft.description.trim(),
            'place_id': draft.placeId,
            'start_date': draft.startDate.toUtc().toIso8601String(),
            'end_date': draft.endDate?.toUtc().toIso8601String(),
            'image_url': imageUrl,
            'active': draft.active,
            'created_by': user.id,
          })
          .select('''
            id,
            title,
            description,
            place_id,
            start_date,
            end_date,
            image_url,
            active,
            created_by,
            created_at,
            places ( id, name )
          ''')
          .single();

      await refresh(silent: true);
      return CampusEvent.fromMap(row);
    } on PostgrestException catch (error) {
      await _cleanupOrphanImage(uploadedImagePath);
      if (error.code == '23514') {
        throw StateError(
          'La fecha de término debe ser igual o posterior a la fecha de inicio.',
        );
      }
      if (error.code == '42501') {
        throw StateError(
          'Permisos insuficientes para crear eventos en Supabase.',
        );
      }
      throw StateError('No se pudo crear el evento: ${error.message}');
    } catch (error) {
      await _cleanupOrphanImage(uploadedImagePath);
      if (error is StateError) rethrow;
      throw StateError('No se pudo crear el evento.');
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<CampusEvent> updateEvent(
    CampusEvent existing,
    EventDraft draft,
  ) async {
    if (draft.endDate != null && draft.endDate!.isBefore(draft.startDate)) {
      throw StateError(
        'La fecha de finalización no puede ser anterior a la fecha de inicio.',
      );
    }

    if (draft.imageFile != null) {
      final err = CampusValidators.validateImageFile(
        fileName: draft.imageFile!.name,
        bytes: draft.imageFile!.bytes,
      );
      if (err != null) throw StateError(err);
    }

    _saving = true;
    notifyListeners();

    String? uploadedImagePath;

    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 220));
        final updated = existing.copyWith(
          title: draft.title.trim(),
          description: draft.description.trim(),
          startDate: draft.startDate,
          endDate: draft.endDate,
          clearEndDate: draft.endDate == null,
          placeId: draft.placeId,
          placeName: draft.placeName,
          clearPlaceId: draft.placeId == null,
          imageUrl: draft.imageFile != null
              ? 'demo://place-images/events/${existing.id}/${draft.imageFile!.name}'
              : existing.imageUrl,
          clearImageUrl: draft.removeExistingImage && draft.imageFile == null,
          active: draft.active,
        );
        _events = _events
            .map((e) => e.id == existing.id ? updated : e)
            .toList()
          ..sort((a, b) => a.startDate.compareTo(b.startDate));
        return updated;
      }

      String? nextImageUrl = draft.removeExistingImage
          ? null
          : existing.imageUrl;
      if (draft.imageFile != null) {
        final uploaded = await _uploadEventImage(existing.id, draft.imageFile!);
        uploadedImagePath = uploaded.$1;
        nextImageUrl = uploaded.$2;
      }

      final row = await SupabaseInitializer.client
          .from('events')
          .update(<String, dynamic>{
            'title': draft.title.trim(),
            'description': draft.description.trim(),
            'place_id': draft.placeId,
            'start_date': draft.startDate.toUtc().toIso8601String(),
            'end_date': draft.endDate?.toUtc().toIso8601String(),
            'image_url': nextImageUrl,
            'active': draft.active,
          })
          .eq('id', existing.id)
          .select('''
            id,
            title,
            description,
            place_id,
            start_date,
            end_date,
            image_url,
            active,
            created_by,
            created_at,
            places ( id, name )
          ''')
          .single();

      if ((draft.imageFile != null || draft.removeExistingImage) &&
          existing.imageUrl != null) {
        await _tryRemoveImageByPublicUrl(existing.imageUrl!);
      }

      await refresh(silent: true);
      return CampusEvent.fromMap(row);
    } on PostgrestException catch (error) {
      await _cleanupOrphanImage(uploadedImagePath);
      throw StateError('No se pudo actualizar el evento: ${error.message}');
    } catch (error) {
      await _cleanupOrphanImage(uploadedImagePath);
      if (error is StateError) rethrow;
      throw StateError('No se pudo actualizar el evento.');
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<void> toggleEventActive(CampusEvent event, bool active) async {
    _saving = true;
    notifyListeners();
    try {
      if (!SupabaseInitializer.isReady) {
        _events = _events
            .map((e) => e.id == event.id ? e.copyWith(active: active) : e)
            .toList();
        return;
      }

      await SupabaseInitializer.client
          .from('events')
          .update(<String, dynamic>{'active': active})
          .eq('id', event.id);

      await refresh(silent: true);
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<void> deleteEventPermanently(CampusEvent event) async {
    _saving = true;
    notifyListeners();
    try {
      if (!SupabaseInitializer.isReady) {
        _events = _events.where((e) => e.id != event.id).toList();
        return;
      }

      await SupabaseInitializer.client
          .from('events')
          .delete()
          .eq('id', event.id);

      if (event.imageUrl != null) {
        await _tryRemoveImageByPublicUrl(event.imageUrl!);
      }

      await refresh(silent: true);
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<(String, String)> _uploadEventImage(
    String eventId,
    PickedUploadFile file,
  ) async {
    final mime = CampusValidators.detectImageContentType(file.name, file.bytes);
    final ext = CampusValidators.extensionForImageMime(mime);
    // Convención propuesta en docs/integracion.md sección 11.1
    final storagePath = 'events/$eventId/${_uuid.v4()}.$ext';
    final storage = SupabaseInitializer.client.storage.from('place-images');

    await storage.uploadBinary(
      storagePath,
      file.bytes,
      fileOptions: FileOptions(contentType: mime, upsert: false),
    );

    return (storagePath, storage.getPublicUrl(storagePath));
  }

  Future<void> _cleanupOrphanImage(String? path) async {
    if (path == null || !SupabaseInitializer.isReady) return;
    try {
      await SupabaseInitializer.client.storage.from('place-images').remove(
        <String>[path],
      );
    } catch (_) {}
  }

  Future<void> _tryRemoveImageByPublicUrl(String publicUrl) async {
    const marker = '/storage/v1/object/public/place-images/';
    final index = publicUrl.indexOf(marker);
    if (index == -1) return;
    final internalPath = Uri.decodeComponent(
      publicUrl.substring(index + marker.length).split('?').first,
    );
    if (internalPath.isEmpty) return;
    try {
      await SupabaseInitializer.client.storage.from('place-images').remove(
        <String>[internalPath],
      );
    } catch (_) {}
  }

  void _subscribeRealtime() {
    if (!SupabaseInitializer.isReady || _channel != null) return;

    _channel = SupabaseInitializer.client
        .channel('campus-events-changes')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'events',
          callback: (_) async {
            await refresh(silent: true);
          },
        )
        .subscribe((status, [_]) {
          _realtimeConnected = status == RealtimeSubscribeStatus.subscribed;
          notifyListeners();
        });
  }

  List<CampusEvent> _buildDemoEvents() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return <CampusEvent>[
      CampusEvent(
        id: 'evt-demo-01',
        title: 'Recorrido guiado de bienvenida por laboratorios',
        description:
            'Punto de reunión en la recepción del edificio principal para conocer los laboratorios de planta baja.',
        placeId: 'seed-place-05',
        placeName: 'Lobby',
        startDate: today.add(const Duration(hours: 11)),
        endDate: today.add(const Duration(hours: 12, minutes: 30)),
        active: true,
        createdAt: now,
      ),
      CampusEvent(
        id: 'evt-demo-02',
        title: 'Demostración abierta de prototipos embebidos',
        description:
            'Presentación de proyectos estudiantiles de instrumentación y sistemas digitales.',
        placeId: 'seed-place-06',
        placeName: 'Laboratorio de electrónica',
        startDate: today.add(const Duration(days: 1, hours: 13)),
        endDate: today.add(const Duration(days: 1, hours: 15)),
        active: true,
        createdAt: now,
      ),
    ];
  }
}
