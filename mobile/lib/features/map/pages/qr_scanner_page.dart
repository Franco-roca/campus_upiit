import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// Punto de entrada aislado para el lector de códigos QR y apertura de AR (Sprints 3 y 4).
class QrScannerPage extends StatelessWidget {
  const QrScannerPage({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Escanear código QR'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.border),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 210,
                    height: 210,
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border, width: 1.5),
                    ),
                    child: Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 64,
                      color: palette.textMuted,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Apunta al identificador del lugar',
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Coloca dentro del recuadro el código QR ubicado en la entrada del laboratorio o espacio para abrir su ficha e información interactiva.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
