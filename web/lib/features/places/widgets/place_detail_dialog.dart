import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../models/campus_place.dart';

/// Muestra el detalle completo de un lugar, incluyendo su código QR listo para
/// imprimir/probar y el estado de sus recursos multimedia.
Future<void> showPlaceDetailDialog(
  BuildContext context, {
  required CampusPlace place,
  VoidCallback? onEdit,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => _PlaceDetailDialog(place: place, onEdit: onEdit),
  );
}

class _PlaceDetailDialog extends StatelessWidget {
  const _PlaceDetailDialog({required this.place, this.onEdit});

  final CampusPlace place;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;

    return AlertDialog(
      title: Row(
        children: <Widget>[
          Expanded(child: Text(place.name, style: textTheme.titleLarge)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: place.active
                  ? palette.successSurface
                  : palette.dangerSurface,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              place.active ? 'Activo' : 'Inactivo',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: place.active ? palette.successText : palette.dangerText,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: width < 620 ? width - 32 : 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (place.hasImage && !place.imageUrl!.startsWith('demo://')) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.network(
                      place.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        color: palette.subtleFill,
                        alignment: Alignment.center,
                        child: const Text('No se pudo cargar la fotografía'),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Text(place.description, style: textTheme.bodyLarge),
              const SizedBox(height: 16),
              _MetaRow(
                label: 'Categoría',
                value: CampusPlace.categoryLabel(place.category),
              ),
              _MetaRow(label: 'Ubicación', value: place.formattedLocation),
              _MetaRow(
                label: 'Edificio',
                value: place.building ?? 'Sin asignar',
              ),
              _MetaRow(
                label: 'Modelo 3D (.glb)',
                value: place.hasModel ? place.modelUrl! : 'No cargado aún',
              ),
              _MetaRow(
                label: 'Última actualización',
                value: CampusDateFormatter.formatDateTime(place.updatedAt),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: QrImageView(
                        data: place.qrCode,
                        size: 92,
                        version: QrVersions.auto,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Identificador QR del lugar',
                            style: textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          SelectableText(
                            place.qrCode,
                            style: textTheme.bodyMedium?.copyWith(
                              fontFamily: 'monospace',
                              color: palette.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: place.qrCode),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Identificador QR copiado al portapapeles.',
                                  ),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 34),
                            ),
                            icon: const Icon(Icons.copy, size: 15),
                            label: const Text('Copiar slug QR'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        if (onEdit != null)
          OutlinedButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              onEdit!();
            },
            icon: const Icon(Icons.edit_outlined, size: 17),
            label: const Text('Editar lugar'),
          ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 145,
            child: Text(label, style: textTheme.bodySmall),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: textTheme.bodyMedium?.copyWith(
                color: context.palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
