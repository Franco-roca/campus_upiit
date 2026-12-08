import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/status_banner.dart';
import '../models/campus_place.dart';
import '../services/places_controller.dart';

/// Diálogo responsivo para crear o editar un lugar (`public.places`) y cargar
/// su fotografía (`place-images`) y modelo 3D `.glb` (`place-models`).
Future<bool?> showPlaceFormDialog(
  BuildContext context, {
  required PlacesController placesController,
  CampusPlace? existing,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _PlaceFormDialog(
      placesController: placesController,
      existing: existing,
    ),
  );
}

class _PlaceFormDialog extends StatefulWidget {
  const _PlaceFormDialog({
    required this.placesController,
    this.existing,
  });

  final PlacesController placesController;
  final CampusPlace? existing;

  @override
  State<_PlaceFormDialog> createState() => _PlaceFormDialogState();
}

class _PlaceFormDialogState extends State<_PlaceFormDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _qrController;
  late final TextEditingController _buildingController;
  late final TextEditingController _latController;
  late final TextEditingController _lngController;
  late final TextEditingController _mapXController;
  late final TextEditingController _mapYController;

  late String _category;
  String? _zone;
  int? _floor;
  late bool _active;
  bool _qrManuallyEdited = false;

  PickedUploadFile? _newImage;
  PickedUploadFile? _newModel;
  bool _removeExistingImage = false;
  bool _removeExistingModel = false;
  String? _formError;
  bool _submitting = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _nameController = TextEditingController(text: p?.name ?? '');
    _descriptionController = TextEditingController(text: p?.description ?? '');
    _qrController = TextEditingController(text: p?.qrCode ?? '');
    _buildingController = TextEditingController(text: p?.building ?? '');
    _latController = TextEditingController(
      text: p?.latitude?.toString() ?? '',
    );
    _lngController = TextEditingController(
      text: p?.longitude?.toString() ?? '',
    );
    _mapXController = TextEditingController(text: p?.mapX?.toString() ?? '');
    _mapYController = TextEditingController(text: p?.mapY?.toString() ?? '');

    _category = p != null && CampusPlace.allowedCategories.contains(p.category)
        ? p.category
        : 'academico';
    _zone = p?.zone;
    _floor = p?.floor;
    _active = p?.active ?? true;
    _qrManuallyEdited = _isEditing;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _qrController.dispose();
    _buildingController.dispose();
    _latController.dispose();
    _lngController.dispose();
    _mapXController.dispose();
    _mapYController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    setState(() => _formError = null);
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['jpg', 'jpeg', 'png', 'webp'],
    );
    if (files.isEmpty) return;
    final file = files.single;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final err = CampusValidators.validateImageFile(
      fileName: file.name,
      bytes: bytes,
    );
    if (err != null) {
      setState(() => _formError = err);
      return;
    }
    setState(() {
      _newImage = PickedUploadFile(name: file.name, bytes: bytes);
      _removeExistingImage = false;
    });
  }

  Future<void> _pickModel() async {
    setState(() => _formError = null);
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['glb'],
    );
    if (files.isEmpty) return;
    final file = files.single;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final err = CampusValidators.validateGlbFile(
      fileName: file.name,
      bytes: bytes,
    );
    if (err != null) {
      setState(() => _formError = err);
      return;
    }
    setState(() {
      _newModel = PickedUploadFile(name: file.name, bytes: bytes);
      _removeExistingModel = false;
    });
  }

  Future<void> _save() async {
    setState(() => _formError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final draft = PlaceDraft(
      name: _nameController.text,
      description: _descriptionController.text,
      category: _category,
      qrCode: _qrController.text,
      active: _active,
      zone: _zone,
      building: _buildingController.text,
      floor: _floor,
      latitude: double.tryParse(_latController.text.trim()),
      longitude: double.tryParse(_lngController.text.trim()),
      mapX: double.tryParse(_mapXController.text.trim()),
      mapY: double.tryParse(_mapYController.text.trim()),
      imageFile: _newImage,
      modelFile: _newModel,
      removeExistingImage: _removeExistingImage,
      removeExistingModel: _removeExistingModel,
    );

    setState(() => _submitting = true);
    try {
      if (_isEditing) {
        await widget.placesController.updatePlace(widget.existing!, draft);
      } else {
        await widget.placesController.createPlace(draft);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _formError = error.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final dialogWidth = screenWidth < 680 ? screenWidth - 32 : 660.0;

    return AlertDialog(
      title: Text(
        _isEditing ? 'Editar lugar: ${widget.existing!.name}' : 'Nuevo lugar',
        style: textTheme.titleLarge,
      ),
      content: SizedBox(
        width: dialogWidth,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (_formError != null) ...<Widget>[
                  StatusBanner(message: _formError!, tone: BannerTone.danger),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: _nameController,
                  enabled: !_submitting,
                  decoration: const InputDecoration(
                    labelText: 'Nombre del lugar *',
                    hintText: 'Ej. Laboratorio de cómputo 1',
                  ),
                  onChanged: (value) {
                    if (!_isEditing && !_qrManuallyEdited) {
                      _qrController.text = CampusValidators.suggestQrSlug(
                        value,
                      );
                    }
                  },
                  validator: (value) => CampusValidators.validateRequiredText(
                    value,
                    fieldName: 'nombre',
                    minLength: 3,
                    maxLength: 100,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  enabled: !_submitting,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Descripción *',
                    hintText: 'Describe qué actividades o servicios ofrece este espacio.',
                  ),
                  validator: (value) => CampusValidators.validateRequiredText(
                    value,
                    fieldName: 'descripción',
                    minLength: 10,
                    maxLength: 1000,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    SizedBox(
                      width: dialogWidth > 500 ? 318 : double.infinity,
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _category,
                        decoration: const InputDecoration(
                          labelText: 'Categoría *',
                        ),
                        items: CampusPlace.allowedCategories
                            .map(
                              (c) => DropdownMenuItem<String>(
                                value: c,
                                child: Text(CampusPlace.categoryLabel(c)),
                              ),
                            )
                            .toList(),
                        onChanged: _submitting
                            ? null
                            : (val) {
                                if (val != null) {
                                  setState(() => _category = val);
                                }
                              },
                      ),
                    ),
                    SizedBox(
                      width: dialogWidth > 500 ? 318 : double.infinity,
                      child: DropdownButtonFormField<String?>(
                        isExpanded: true,
                        initialValue: _zone,
                        decoration: const InputDecoration(
                          labelText: 'Zona del campus',
                        ),
                        items: <DropdownMenuItem<String?>>[
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Sin zona asignada'),
                          ),
                          ...CampusPlace.allowedZones.map(
                            (z) => DropdownMenuItem<String?>(
                              value: z,
                              child: Text(CampusPlace.zoneLabel(z)),
                            ),
                          ),
                        ],
                        onChanged: _submitting
                            ? null
                            : (val) {
                                setState(() {
                                  _zone = val;
                                  if (val == 'edificio_principal' &&
                                      _buildingController.text.trim().isEmpty) {
                                    _buildingController.text = 'principal';
                                  }
                                });
                              },
                      ),
                    ),
                    SizedBox(
                      width: dialogWidth > 500 ? 318 : double.infinity,
                      child: TextFormField(
                        controller: _buildingController,
                        enabled: !_submitting,
                        decoration: const InputDecoration(
                          labelText: 'Edificio (opcional)',
                          hintText: 'Ej. principal',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: dialogWidth > 500 ? 318 : double.infinity,
                      child: DropdownButtonFormField<int?>(
                        isExpanded: true,
                        initialValue: _floor,
                        decoration: const InputDecoration(
                          labelText: 'Planta / nivel',
                        ),
                        items: const <DropdownMenuItem<int?>>[
                          DropdownMenuItem<int?>(
                            value: null,
                            child: Text('Sin nivel asignado'),
                          ),
                          DropdownMenuItem<int?>(
                            value: 0,
                            child: Text('Planta baja (0)'),
                          ),
                          DropdownMenuItem<int?>(
                            value: 1,
                            child: Text('Planta alta (1)'),
                          ),
                        ],
                        onChanged: _submitting
                            ? null
                            : (val) => setState(() => _floor = val),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _qrController,
                  enabled: !_submitting && !_isEditing,
                  onChanged: (_) => _qrManuallyEdited = true,
                  decoration: InputDecoration(
                    labelText: 'Identificador QR (qr_code) *',
                    hintText: 'ej. lab-computo-1',
                    helperText: _isEditing
                        ? 'Bloqueado en edición para conservar compatibilidad con los códigos QR físicos.'
                        : 'Identificador único en minúsculas y guiones.',
                    prefixIcon: Icon(
                      _isEditing ? Icons.lock_outline : Icons.qr_code_2,
                      size: 19,
                    ),
                  ),
                  validator: CampusValidators.validateQrCode,
                ),
                const SizedBox(height: 16),
                Text(
                  'Archivos multimedia (Supabase Storage)',
                  style: textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                _StorageFileBox(
                  palette: palette,
                  title: 'Fotografía del lugar (.jpg, .png, .webp · máx. 5 MB)',
                  icon: Icons.image_outlined,
                  existingUrl: _removeExistingImage
                      ? null
                      : widget.existing?.imageUrl,
                  newFile: _newImage,
                  onPick: _submitting ? null : _pickImage,
                  onClear: _submitting
                      ? null
                      : () {
                          setState(() {
                            _newImage = null;
                            if (widget.existing?.hasImage == true) {
                              _removeExistingImage = true;
                            }
                          });
                        },
                ),
                const SizedBox(height: 10),
                _StorageFileBox(
                  palette: palette,
                  title: 'Modelo 3D para WebAR (.glb · máx. 20 MB)',
                  icon: Icons.view_in_ar_outlined,
                  existingUrl: _removeExistingModel
                      ? null
                      : widget.existing?.modelUrl,
                  newFile: _newModel,
                  onPick: _submitting ? null : _pickModel,
                  onClear: _submitting
                      ? null
                      : () {
                          setState(() {
                            _newModel = null;
                            if (widget.existing?.hasModel == true) {
                              _removeExistingModel = true;
                            }
                          });
                        },
                ),
                const SizedBox(height: 14),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    'Coordenadas de mapa y geolocalización (opcional)',
                    style: textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    'Campos para integración del plano interactivo (map_x, map_y en rango 0 a 1).',
                    style: textTheme.bodySmall,
                  ),
                  children: <Widget>[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: <Widget>[
                        SizedBox(
                          width: 150,
                          child: TextFormField(
                            controller: _mapXController,
                            enabled: !_submitting,
                            decoration: const InputDecoration(
                              labelText: 'map_x (0 - 1)',
                            ),
                            validator: (v) =>
                                CampusValidators.validateDoubleRange(
                                  v,
                                  fieldName: 'map_x',
                                  min: 0,
                                  max: 1,
                                ),
                          ),
                        ),
                        SizedBox(
                          width: 150,
                          child: TextFormField(
                            controller: _mapYController,
                            enabled: !_submitting,
                            decoration: const InputDecoration(
                              labelText: 'map_y (0 - 1)',
                            ),
                            validator: (v) =>
                                CampusValidators.validateDoubleRange(
                                  v,
                                  fieldName: 'map_y',
                                  min: 0,
                                  max: 1,
                                ),
                          ),
                        ),
                        SizedBox(
                          width: 150,
                          child: TextFormField(
                            controller: _latController,
                            enabled: !_submitting,
                            decoration: const InputDecoration(
                              labelText: 'Latitud (-90 a 90)',
                            ),
                            validator: (v) =>
                                CampusValidators.validateDoubleRange(
                                  v,
                                  fieldName: 'Latitud',
                                  min: -90,
                                  max: 90,
                                ),
                          ),
                        ),
                        SizedBox(
                          width: 150,
                          child: TextFormField(
                            controller: _lngController,
                            enabled: !_submitting,
                            decoration: const InputDecoration(
                              labelText: 'Longitud (-180 a 180)',
                            ),
                            validator: (v) =>
                                CampusValidators.validateDoubleRange(
                                  v,
                                  fieldName: 'Longitud',
                                  min: -180,
                                  max: 180,
                                ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
                const SizedBox(height: 6),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Lugar activo y visible para visitantes'),
                  subtitle: const Text(
                    'Si lo desactivas, se conserva el historial pero deja de mostrarse en el catálogo móvil.',
                  ),
                  value: _active,
                  onChanged: _submitting
                      ? null
                      : (value) => setState(() => _active = value),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _save,
          child: _submitting
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: palette.primaryActionFg,
                  ),
                )
              : Text(_isEditing ? 'Guardar cambios' : 'Crear lugar'),
        ),
      ],
    );
  }
}

class _StorageFileBox extends StatelessWidget {
  const _StorageFileBox({
    required this.palette,
    required this.title,
    required this.icon,
    required this.existingUrl,
    required this.newFile,
    required this.onPick,
    required this.onClear,
  });

  final AppPalette palette;
  final String title;
  final IconData icon;
  final String? existingUrl;
  final PickedUploadFile? newFile;
  final VoidCallback? onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasNew = newFile != null;
    final hasExisting = (existingUrl ?? '').isNotEmpty;

    String statusText = 'Sin archivo cargado';
    if (hasNew) {
      final kb = (newFile!.bytes.lengthInBytes / 1024).toStringAsFixed(1);
      statusText = 'Nuevo archivo listo: ${newFile!.name} ($kb KB)';
    } else if (hasExisting) {
      statusText = 'Archivo actual guardado en Storage';
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 22, color: palette.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  statusText,
                  style: textTheme.bodySmall?.copyWith(
                    color: hasNew ? palette.successText : palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (hasNew || hasExisting)
            IconButton(
              tooltip: 'Quitar archivo',
              onPressed: onClear,
              icon: Icon(Icons.close, size: 18, color: palette.dangerText),
            ),
          const SizedBox(width: 4),
          FilledButton.icon(
            onPressed: onPick,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 38),
              backgroundColor: palette.primaryActionBg,
              foregroundColor: palette.primaryActionFg,
            ),
            icon: const Icon(Icons.upload_file_outlined, size: 17),
            label: Text(
              hasNew || hasExisting ? 'Cambiar archivo' : 'Subir archivo',
            ),
          ),
        ],
      ),
    );
  }
}
