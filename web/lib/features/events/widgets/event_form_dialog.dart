import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/status_banner.dart';
import '../../places/models/campus_place.dart';
import '../../places/services/places_controller.dart';
import '../models/campus_event.dart';
import '../services/events_controller.dart';

Future<bool?> showEventFormDialog(
  BuildContext context, {
  required EventsController eventsController,
  required List<CampusPlace> places,
  CampusEvent? existing,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _EventFormDialog(
      eventsController: eventsController,
      places: places,
      existing: existing,
    ),
  );
}

class _EventFormDialog extends StatefulWidget {
  const _EventFormDialog({
    required this.eventsController,
    required this.places,
    this.existing,
  });

  final EventsController eventsController;
  final List<CampusPlace> places;
  final CampusEvent? existing;

  @override
  State<_EventFormDialog> createState() => _EventFormDialogState();
}

class _EventFormDialogState extends State<_EventFormDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  String? _selectedPlaceId;
  late DateTime _startDate;
  DateTime? _endDate;
  late bool _active;

  PickedUploadFile? _newImage;
  bool _removeExistingImage = false;
  String? _error;
  bool _submitting = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _descriptionController = TextEditingController(text: e?.description ?? '');
    _selectedPlaceId = e?.placeId;
    _startDate =
        e?.startDate.toLocal() ?? DateTime.now().add(const Duration(hours: 2));
    _endDate = e?.endDate?.toLocal();
    _active = e?.active ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (date == null || !mounted) return null;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return null;

    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickImage() async {
    setState(() => _error = null);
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
      setState(() => _error = err);
      return;
    }
    setState(() {
      _newImage = PickedUploadFile(name: file.name, bytes: bytes);
      _removeExistingImage = false;
    });
  }

  Future<void> _save() async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      setState(() {
        _error =
            'La fecha de finalización no puede ser anterior a la fecha de inicio.';
      });
      return;
    }

    String? placeName;
    if (_selectedPlaceId != null) {
      for (final p in widget.places) {
        if (p.id == _selectedPlaceId) {
          placeName = p.name;
          break;
        }
      }
    }

    final draft = EventDraft(
      title: _titleController.text,
      description: _descriptionController.text,
      startDate: _startDate,
      endDate: _endDate,
      placeId: _selectedPlaceId,
      placeName: placeName,
      imageFile: _newImage,
      removeExistingImage: _removeExistingImage,
      active: _active,
    );

    setState(() => _submitting = true);
    try {
      if (_isEditing) {
        await widget.eventsController.updateEvent(widget.existing!, draft);
      } else {
        await widget.eventsController.createEvent(draft);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = error.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final dialogWidth = screenWidth < 640 ? screenWidth - 32 : 580.0;

    return AlertDialog(
      title: Text(
        _isEditing ? 'Editar evento' : 'Nuevo evento del campus',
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
                if (_error != null) ...<Widget>[
                  StatusBanner(message: _error!, tone: BannerTone.danger),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: _titleController,
                  enabled: !_submitting,
                  decoration: const InputDecoration(
                    labelText: 'Título del evento *',
                    hintText: 'Ej. Feria de proyectos de ingeniería',
                  ),
                  validator: (v) => CampusValidators.validateRequiredText(
                    v,
                    fieldName: 'título',
                    minLength: 4,
                    maxLength: 140,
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
                  ),
                  validator: (v) => CampusValidators.validateRequiredText(
                    v,
                    fieldName: 'descripción',
                    minLength: 10,
                    maxLength: 1200,
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  isExpanded: true,
                  initialValue: widget.places.any((p) => p.id == _selectedPlaceId)
                      ? _selectedPlaceId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Lugar del campus (opcional)',
                  ),
                  items: <DropdownMenuItem<String?>>[
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text(
                        'General / Todo el campus',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ...widget.places.map(
                      (p) => DropdownMenuItem<String?>(
                        value: p.id,
                        child: Text(
                          p.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() => _selectedPlaceId = v),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    SizedBox(
                      width: dialogWidth > 460 ? 280 : double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _submitting
                            ? null
                            : () async {
                                final picked = await _pickDateTime(_startDate);
                                if (picked != null) {
                                  setState(() => _startDate = picked);
                                }
                              },
                        icon: const Icon(Icons.event_outlined, size: 18),
                        label: Text(
                          'Inicio: ${CampusDateFormatter.formatDateTime(_startDate)}',
                        ),
                      ),
                    ),
                    SizedBox(
                      width: dialogWidth > 460 ? 280 : double.infinity,
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _submitting
                                  ? null
                                  : () async {
                                      final picked = await _pickDateTime(
                                        _endDate ??
                                            _startDate.add(
                                              const Duration(hours: 2),
                                            ),
                                      );
                                      if (picked != null) {
                                        setState(() => _endDate = picked);
                                      }
                                    },
                              icon: const Icon(Icons.schedule, size: 18),
                              label: Text(
                                _endDate == null
                                    ? 'Fin: Sin definir'
                                    : 'Fin: ${CampusDateFormatter.formatDateTime(_endDate!)}',
                              ),
                            ),
                          ),
                          if (_endDate != null)
                            IconButton(
                              tooltip: 'Quitar fecha de fin',
                              onPressed: _submitting
                                  ? null
                                  : () => setState(() => _endDate = null),
                              icon: const Icon(Icons.close, size: 18),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: palette.border),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.image_outlined,
                        size: 20,
                        color: palette.textSecondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _newImage != null
                              ? 'Imagen lista: ${_newImage!.name}'
                              : (!_removeExistingImage &&
                                      (widget.existing?.imageUrl ?? '')
                                          .isNotEmpty)
                                  ? 'Portada guardada en Storage'
                                  : 'Sin imagen de portada (.jpg, .png, .webp · máx. 5 MB)',
                          style: textTheme.bodySmall,
                        ),
                      ),
                      if (_newImage != null ||
                          (!_removeExistingImage &&
                              (widget.existing?.imageUrl ?? '').isNotEmpty))
                        IconButton(
                          tooltip: 'Quitar portada',
                          onPressed: _submitting
                              ? null
                              : () {
                                  setState(() {
                                    _newImage = null;
                                    _removeExistingImage = true;
                                  });
                                },
                          icon: Icon(
                            Icons.close,
                            size: 18,
                            color: palette.dangerText,
                          ),
                        ),
                      OutlinedButton(
                        onPressed: _submitting ? null : _pickImage,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 36),
                        ),
                        child: const Text('Seleccionar'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Evento activo y publicado'),
                  subtitle: const Text(
                    'Los visitantes recibirán la actualización en tiempo real en la app móvil.',
                  ),
                  value: _active,
                  onChanged: _submitting
                      ? null
                      : (v) => setState(() => _active = v),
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
              : Text(_isEditing ? 'Guardar cambios' : 'Publicar evento'),
        ),
      ],
    );
  }
}
