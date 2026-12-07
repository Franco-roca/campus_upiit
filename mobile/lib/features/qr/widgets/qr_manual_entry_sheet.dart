import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../catalog/models/place.dart';
import '../../catalog/services/places_controller.dart';
import '../data/qr_code_resolver.dart';

/// Entrada manual del identificador de una instalación.
///
/// Alternativa a la cámara (sin cámara, permiso denegado, QR deteriorado o
/// pruebas en navegador). Usa exactamente [resolveQrContent], igual que el
/// escáner, y se presenta como entrada manual, nunca como lectura de cámara.
/// Devuelve el lugar resuelto o `null` si se cancela.
class QrManualEntrySheet extends StatefulWidget {
  const QrManualEntrySheet({super.key, required this.placesController});

  final PlacesController placesController;

  static Future<Place?> show(
    BuildContext context, {
    required PlacesController placesController,
  }) {
    return showModalBottomSheet<Place>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => QrManualEntrySheet(placesController: placesController),
    );
  }

  @override
  State<QrManualEntrySheet> createState() => _QrManualEntrySheetState();
}

class _QrManualEntrySheetState extends State<QrManualEntrySheet> {
  final TextEditingController _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final result = resolveQrContent(_text.text, widget.placesController);
    switch (result) {
      case QrResolved(:final place):
        Navigator.of(context).pop(place);
      case QrRejected(:final reason):
        setState(() => _error = reason.message);
      case QrCatalogUnavailable(:final loading):
        setState(
          () => _error = loading
              ? 'Las instalaciones todavía se están cargando. Inténtalo en unos segundos.'
              : 'No se pudo cargar la lista de instalaciones. Reintenta desde el escáner.',
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text('Escribir identificador', style: textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              'Entrada manual: escribe el identificador impreso bajo el código QR de la instalación (por ejemplo, lab-fisica). No cuenta como lectura de cámara.',
              style: textTheme.bodyMedium?.copyWith(
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey<String>('qr-manual-field'),
              controller: _text,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.go,
              keyboardType: TextInputType.visiblePassword,
              inputFormatters: <TextInputFormatter>[
                LengthLimitingTextInputFormatter(200),
                // Comodidad al escribir; la validación sigue siendo la misma.
                TextInputFormatter.withFunction(
                  (oldValue, newValue) =>
                      newValue.copyWith(text: newValue.text.toLowerCase()),
                ),
              ],
              decoration: InputDecoration(
                labelText: 'Identificador de la instalación',
                errorText: _error,
                errorMaxLines: 3,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey<String>('qr-manual-submit'),
              onPressed: _submit,
              child: const Text('Abrir ficha'),
            ),
          ],
        ),
      ),
    );
  }
}
