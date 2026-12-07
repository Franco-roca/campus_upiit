import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/supabase_initializer.dart';
import '../../../core/utils/validators.dart';
import '../models/campus_place.dart';

/// Archivo binario seleccionado desde el navegador para subir a Storage.
class PickedUploadFile {
  const PickedUploadFile({
    required this.name,
    required this.bytes,
  });

  final String name;
  final Uint8List bytes;
}

/// Datos validados del formulario de creación o edición de un lugar.
class PlaceDraft {
  const PlaceDraft({
    required this.name,
    required this.description,
    required this.category,
    required this.qrCode,
    required this.active,
    this.zone,
    this.building,
    this.floor,
    this.latitude,
    this.longitude,
    this.mapX,
    this.mapY,
    this.imageFile,
    this.modelFile,
    this.removeExistingImage = false,
    this.removeExistingModel = false,
  });

  final String name;
  final String description;
  final String category;
  final String qrCode;
  final bool active;
  final String? zone;
  final String? building;
  final int? floor;
  final double? latitude;
  final double? longitude;
  final double? mapX;
  final double? mapY;
  final PickedUploadFile? imageFile;
  final PickedUploadFile? modelFile;
  final bool removeExistingImage;
  final bool removeExistingModel;
}

/// Controlador CRUD de `public.places`, carga de fotografías (`place-images`)
/// y modelos `.glb` (`place-models`), y suscripción en tiempo real.
class PlacesController extends ChangeNotifier {
  static const Uuid _uuid = Uuid();

  List<CampusPlace> _places = <CampusPlace>[];
  bool _loading = false;
  bool _saving = false;
  bool _realtimeConnected = false;
  String? _errorMessage;
  RealtimeChannel? _channel;

  List<CampusPlace> get places => List<CampusPlace>.unmodifiable(_places);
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
    _places = <CampusPlace>[];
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
        if (_places.isEmpty) {
          _places = _buildSeedDemoPlaces();
        }
        _errorMessage = null;
        return;
      }

      final rows = await SupabaseInitializer.client
          .from('places')
          .select('*')
          .order('name', ascending: true);

      _places = (rows as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(CampusPlace.fromMap)
          .toList();
      _errorMessage = null;
    } on PostgrestException catch (error) {
      _errorMessage = error.code == '42501'
          ? 'No tienes permisos para consultar el catálogo administrativo.'
          : 'No se pudo cargar el catálogo de lugares desde Supabase.';
    } catch (_) {
      _errorMessage = 'Error de conexión al consultar los lugares.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<CampusPlace> createPlace(PlaceDraft draft) async {
    _saving = true;
    notifyListeners();

    String? uploadedImagePath;
    String? uploadedModelPath;

    try {
      if (draft.imageFile != null) {
        final imageErr = CampusValidators.validateImageFile(
          fileName: draft.imageFile!.name,
          bytes: draft.imageFile!.bytes,
        );
        if (imageErr != null) throw StateError(imageErr);
      }
      if (draft.modelFile != null) {
        final modelErr = CampusValidators.validateGlbFile(
          fileName: draft.modelFile!.name,
          bytes: draft.modelFile!.bytes,
        );
        if (modelErr != null) throw StateError(modelErr);
      }

      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 220));
        if (_places.any((p) => p.qrCode == draft.qrCode.trim())) {
          throw StateError(
            'Ya existe un lugar registrado con ese identificador QR.',
          );
        }
        final now = DateTime.now();
        final id = _uuid.v4();
        final created = CampusPlace(
          id: id,
          name: draft.name.trim(),
          description: draft.description.trim(),
          category: draft.category,
          qrCode: draft.qrCode.trim().toLowerCase(),
          active: draft.active,
          zone: draft.zone,
          building: draft.building?.trim().isEmpty == true
              ? null
              : draft.building?.trim(),
          floor: draft.floor,
          latitude: draft.latitude,
          longitude: draft.longitude,
          mapX: draft.mapX,
          mapY: draft.mapY,
          imageUrl: draft.imageFile != null
              ? 'demo://place-images/$id/${draft.imageFile!.name}'
              : null,
          modelUrl: draft.modelFile != null
              ? 'demo://place-models/$id/${draft.modelFile!.name}'
              : null,
          createdAt: now,
          updatedAt: now,
        );
        _places = <CampusPlace>[..._places, created]
          ..sort((a, b) => a.name.compareTo(b.name));
        return created;
      }

      final supabase = SupabaseInitializer.client;
      final user = supabase.auth.currentUser;
      if (user == null) {
        throw StateError('Sesión no autenticada.');
      }

      final placeId = _uuid.v4();
      String? imageUrl;
      String? modelUrl;

      if (draft.imageFile != null) {
        final uploaded = await _uploadPlaceImage(placeId, draft.imageFile!);
        uploadedImagePath = uploaded.$1;
        imageUrl = uploaded.$2;
      }

      if (draft.modelFile != null) {
        final uploaded = await _uploadPlaceModel(placeId, draft.modelFile!);
        uploadedModelPath = uploaded.$1;
        modelUrl = uploaded.$2;
      }

      final inserted = await supabase
          .from('places')
          .insert(<String, dynamic>{
            'id': placeId,
            'name': draft.name.trim(),
            'description': draft.description.trim(),
            'category': draft.category,
            'zone': draft.zone,
            'building': (draft.building ?? '').trim().isEmpty
                ? null
                : draft.building!.trim(),
            'floor': draft.floor,
            'latitude': draft.latitude,
            'longitude': draft.longitude,
            'map_x': draft.mapX,
            'map_y': draft.mapY,
            'qr_code': draft.qrCode.trim().toLowerCase(),
            'image_url': imageUrl,
            'model_url': modelUrl,
            'active': draft.active,
            'created_by': user.id,
          })
          .select()
          .single();

      final createdPlace = CampusPlace.fromMap(inserted);
      await refresh(silent: true);
      return createdPlace;
    } on PostgrestException catch (error) {
      await _cleanupOrphanUploads(uploadedImagePath, uploadedModelPath);
      if (error.code == '23505') {
        throw StateError(
          'Ya existe un lugar con el código QR "${draft.qrCode}". Usa otro identificador.',
        );
      }
      if (error.code == '23514') {
        throw StateError(
          'Algún valor no cumple las restricciones de la base de datos (zona, planta o coordenadas).',
        );
      }
      if (error.code == '42501') {
        throw StateError(
          'Permisos insuficientes en Supabase para crear lugares.',
        );
      }
      throw StateError('No se pudo guardar el lugar: ${error.message}');
    } catch (error) {
      await _cleanupOrphanUploads(uploadedImagePath, uploadedModelPath);
      if (error is StateError) rethrow;
      throw StateError('No se pudo registrar el lugar. Verifica tu conexión.');
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<CampusPlace> updatePlace(
    CampusPlace existing,
    PlaceDraft draft,
  ) async {
    _saving = true;
    notifyListeners();

    String? uploadedImagePath;
    String? uploadedModelPath;

    try {
      if (draft.imageFile != null) {
        final imageErr = CampusValidators.validateImageFile(
          fileName: draft.imageFile!.name,
          bytes: draft.imageFile!.bytes,
        );
        if (imageErr != null) throw StateError(imageErr);
      }
      if (draft.modelFile != null) {
        final modelErr = CampusValidators.validateGlbFile(
          fileName: draft.modelFile!.name,
          bytes: draft.modelFile!.bytes,
        );
        if (modelErr != null) throw StateError(modelErr);
      }

      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 220));
        final updated = existing.copyWith(
          name: draft.name.trim(),
          description: draft.description.trim(),
          category: draft.category,
          zone: draft.zone,
          clearZone: draft.zone == null,
          building: draft.building?.trim(),
          clearBuilding: (draft.building ?? '').trim().isEmpty,
          floor: draft.floor,
          clearFloor: draft.floor == null,
          latitude: draft.latitude,
          clearLatitude: draft.latitude == null,
          longitude: draft.longitude,
          clearLongitude: draft.longitude == null,
          mapX: draft.mapX,
          clearMapX: draft.mapX == null,
          mapY: draft.mapY,
          clearMapY: draft.mapY == null,
          active: draft.active,
          imageUrl: draft.imageFile != null
              ? 'demo://place-images/${existing.id}/${draft.imageFile!.name}'
              : existing.imageUrl,
          clearImageUrl: draft.removeExistingImage && draft.imageFile == null,
          modelUrl: draft.modelFile != null
              ? 'demo://place-models/${existing.id}/${draft.modelFile!.name}'
              : existing.modelUrl,
          clearModelUrl: draft.removeExistingModel && draft.modelFile == null,
          updatedAt: DateTime.now(),
        );
        _places = _places
            .map((p) => p.id == existing.id ? updated : p)
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        return updated;
      }

      final supabase = SupabaseInitializer.client;
      String? nextImageUrl = draft.removeExistingImage
          ? null
          : existing.imageUrl;
      String? nextModelUrl = draft.removeExistingModel
          ? null
          : existing.modelUrl;

      if (draft.imageFile != null) {
        final uploaded = await _uploadPlaceImage(existing.id, draft.imageFile!);
        uploadedImagePath = uploaded.$1;
        nextImageUrl = uploaded.$2;
      }

      if (draft.modelFile != null) {
        final uploaded = await _uploadPlaceModel(existing.id, draft.modelFile!);
        uploadedModelPath = uploaded.$1;
        nextModelUrl = uploaded.$2;
      }

      // Siguiendo docs/integracion.md (sección 8.6), no se altera qr_code al editar.
      final changes = <String, dynamic>{
        'name': draft.name.trim(),
        'description': draft.description.trim(),
        'category': draft.category,
        'zone': draft.zone,
        'building': (draft.building ?? '').trim().isEmpty
            ? null
            : draft.building!.trim(),
        'floor': draft.floor,
        'latitude': draft.latitude,
        'longitude': draft.longitude,
        'map_x': draft.mapX,
        'map_y': draft.mapY,
        'image_url': nextImageUrl,
        'model_url': nextModelUrl,
        'active': draft.active,
      };

      final row = await supabase
          .from('places')
          .update(changes)
          .eq('id', existing.id)
          .select()
          .single();

      // Si se reemplazó o quitó un archivo anterior, intentamos limpiar Storage.
      if ((draft.imageFile != null || draft.removeExistingImage) &&
          existing.imageUrl != null) {
        await _tryRemoveStorageByPublicUrl('place-images', existing.imageUrl!);
      }
      if ((draft.modelFile != null || draft.removeExistingModel) &&
          existing.modelUrl != null) {
        await _tryRemoveStorageByPublicUrl('place-models', existing.modelUrl!);
      }

      final updatedPlace = CampusPlace.fromMap(row);
      await refresh(silent: true);
      return updatedPlace;
    } on PostgrestException catch (error) {
      await _cleanupOrphanUploads(uploadedImagePath, uploadedModelPath);
      if (error.code == '23514') {
        throw StateError(
          'Alguno de los campos viola las restricciones de PostgreSQL.',
        );
      }
      if (error.code == '42501') {
        throw StateError(
          'Permisos insuficientes en Supabase para actualizar este lugar.',
        );
      }
      throw StateError('Error al actualizar el lugar: ${error.message}');
    } catch (error) {
      await _cleanupOrphanUploads(uploadedImagePath, uploadedModelPath);
      if (error is StateError) rethrow;
      throw StateError('No se pudo actualizar el lugar.');
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<void> togglePlaceActive(CampusPlace place, bool active) async {
    _saving = true;
    notifyListeners();
    try {
      if (!SupabaseInitializer.isReady) {
        _places = _places
            .map(
              (p) => p.id == place.id
                  ? p.copyWith(active: active, updatedAt: DateTime.now())
                  : p,
            )
            .toList();
        return;
      }

      await SupabaseInitializer.client
          .from('places')
          .update(<String, dynamic>{'active': active})
          .eq('id', place.id);

      await refresh(silent: true);
    } on PostgrestException catch (error) {
      throw StateError(
        error.code == '42501'
            ? 'No cuentas con permisos administrativos para cambiar el estado.'
            : 'No se pudo cambiar el estado del lugar.',
      );
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<void> deletePlacePermanently(CampusPlace place) async {
    _saving = true;
    notifyListeners();
    try {
      if (!SupabaseInitializer.isReady) {
        _places = _places.where((p) => p.id != place.id).toList();
        return;
      }

      await SupabaseInitializer.client
          .from('places')
          .delete()
          .eq('id', place.id);

      if (place.imageUrl != null) {
        await _tryRemoveStorageByPublicUrl('place-images', place.imageUrl!);
      }
      if (place.modelUrl != null) {
        await _tryRemoveStorageByPublicUrl('place-models', place.modelUrl!);
      }

      await refresh(silent: true);
    } on PostgrestException catch (error) {
      if (error.code == '23503') {
        throw StateError(
          'Este lugar tiene visitas registradas en el historial y no puede eliminarse físicamente. Desactívalo en su lugar.',
        );
      }
      throw StateError('No se pudo eliminar el lugar: ${error.message}');
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<(String, String)> _uploadPlaceImage(
    String placeId,
    PickedUploadFile file,
  ) async {
    final mime = CampusValidators.detectImageContentType(file.name, file.bytes);
    final ext = CampusValidators.extensionForImageMime(mime);
    final storagePath = '$placeId/${_uuid.v4()}.$ext';
    final storage = SupabaseInitializer.client.storage.from('place-images');

    await storage.uploadBinary(
      storagePath,
      file.bytes,
      fileOptions: FileOptions(contentType: mime, upsert: false),
    );

    final publicUrl = storage.getPublicUrl(storagePath);
    return (storagePath, publicUrl);
  }

  Future<(String, String)> _uploadPlaceModel(
    String placeId,
    PickedUploadFile file,
  ) async {
    final storagePath = '$placeId/${_uuid.v4()}.glb';
    final storage = SupabaseInitializer.client.storage.from('place-models');

    await storage.uploadBinary(
      storagePath,
      file.bytes,
      fileOptions: const FileOptions(
        contentType: 'model/gltf-binary',
        upsert: false,
      ),
    );

    final publicUrl = storage.getPublicUrl(storagePath);
    return (storagePath, publicUrl);
  }

  Future<void> _cleanupOrphanUploads(
    String? imagePath,
    String? modelPath,
  ) async {
    if (!SupabaseInitializer.isReady) return;
    if (imagePath != null) {
      try {
        await SupabaseInitializer.client.storage.from('place-images').remove(
          <String>[imagePath],
        );
      } catch (_) {}
    }
    if (modelPath != null) {
      try {
        await SupabaseInitializer.client.storage.from('place-models').remove(
          <String>[modelPath],
        );
      } catch (_) {}
    }
  }

  Future<void> _tryRemoveStorageByPublicUrl(
    String bucket,
    String publicUrl,
  ) async {
    final marker = '/storage/v1/object/public/$bucket/';
    final index = publicUrl.indexOf(marker);
    if (index == -1) return;
    final internalPath = Uri.decodeComponent(
      publicUrl.substring(index + marker.length).split('?').first,
    );
    if (internalPath.isEmpty) return;
    try {
      await SupabaseInitializer.client.storage.from(bucket).remove(<String>[
        internalPath,
      ]);
    } catch (_) {}
  }

  void _subscribeRealtime() {
    if (!SupabaseInitializer.isReady || _channel != null) return;

    _channel = SupabaseInitializer.client
        .channel('campus-places-changes')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'places',
          callback: (_) async {
            await refresh(silent: true);
          },
        )
        .subscribe((status, [_]) {
          _realtimeConnected = status == RealtimeSubscribeStatus.subscribed;
          notifyListeners();
        });
  }

  List<CampusPlace> _buildSeedDemoPlaces() {
    final now = DateTime.now();
    CampusPlace item(
      int index,
      String name,
      String desc,
      String cat,
      String zone,
      String? building,
      int? floor,
      String qr,
    ) {
      return CampusPlace(
        id: 'seed-place-${index.toString().padLeft(2, '0')}',
        name: name,
        description: desc,
        category: cat,
        zone: zone,
        building: building,
        floor: floor,
        qrCode: qr,
        active: true,
        createdAt: now,
        updatedAt: now,
      );
    }

    return <CampusPlace>[
      item(1, 'Estacionamiento', 'Área de estacionamiento del campus.', 'estacionamiento', 'exterior', null, null, 'estacionamiento'),
      item(2, 'Entrada principal', 'Acceso principal a las instalaciones de la UPIIT.', 'acceso', 'exterior', null, null, 'entrada-principal'),
      item(3, 'Patio principal', 'Espacio común ubicado en la zona principal del campus.', 'area_comun', 'exterior', null, null, 'patio-principal'),
      item(4, 'Entrada del edificio', 'Acceso al edificio principal de la UPIIT.', 'acceso', 'edificio_principal', 'principal', 0, 'entrada-edificio'),
      item(5, 'Lobby', 'Área de recepción y circulación del edificio principal.', 'area_comun', 'edificio_principal', 'principal', 0, 'lobby'),
      item(6, 'Laboratorio de electrónica', 'Espacio destinado a prácticas de electrónica.', 'laboratorio', 'edificio_principal', 'principal', 0, 'lab-electronica'),
      item(7, 'Laboratorio de física', 'Espacio destinado a prácticas experimentales de física.', 'laboratorio', 'edificio_principal', 'principal', 0, 'lab-fisica'),
      item(8, 'Laboratorio de química', 'Espacio destinado a prácticas de química.', 'laboratorio', 'edificio_principal', 'principal', 0, 'lab-quimica'),
      item(9, 'Laboratorio de biología', 'Espacio destinado a prácticas de biología.', 'laboratorio', 'edificio_principal', 'principal', 0, 'lab-biologia'),
      item(10, 'Baños de planta baja', 'Sanitarios ubicados en la planta baja del edificio.', 'sanitarios', 'edificio_principal', 'principal', 0, 'banos-pb'),
      item(11, 'Ventanillas', 'Área de atención y servicios administrativos.', 'administrativo', 'edificio_principal', 'principal', 1, 'ventanillas'),
      item(12, 'Laboratorio de cómputo 1', 'Primer laboratorio destinado a actividades informáticas.', 'laboratorio', 'edificio_principal', 'principal', 1, 'lab-computo-1'),
      item(13, 'Laboratorio de cómputo 2', 'Segundo laboratorio destinado a actividades informáticas.', 'laboratorio', 'edificio_principal', 'principal', 1, 'lab-computo-2'),
      item(14, 'Laboratorio de cómputo 3', 'Tercer laboratorio destinado a actividades informáticas.', 'laboratorio', 'edificio_principal', 'principal', 1, 'lab-computo-3'),
      item(15, 'Sala de maestros', 'Espacio destinado al personal docente.', 'administrativo', 'edificio_principal', 'principal', 1, 'sala-maestros'),
      item(16, 'Baños de planta alta', 'Sanitarios ubicados en la planta alta del edificio.', 'sanitarios', 'edificio_principal', 'principal', 1, 'banos-pa'),
      item(17, 'Baños del patio de maniobras', 'Sanitarios ubicados en la zona del patio de maniobras.', 'sanitarios', 'patio_maniobras', null, null, 'banos-patio-maniobras'),
      item(18, 'Patio de maniobras', 'Espacio abierto del campus identificado como patio de maniobras.', 'area_comun', 'patio_maniobras', null, null, 'patio-maniobras'),
      item(19, 'Pasillo', 'Zona de circulación peatonal.', 'circulacion', 'patio_maniobras', null, null, 'pasillo'),
      item(20, 'Salones', 'Conjunto de salones destinados a actividades académicas.', 'academico', 'patio_maniobras', null, null, 'salones'),
      item(21, 'Salones de fondo', 'Conjunto de salones ubicados al fondo de esta zona.', 'academico', 'patio_maniobras', null, null, 'salones-fondo'),
    ]..sort((a, b) => a.name.compareTo(b.name));
  }
}
