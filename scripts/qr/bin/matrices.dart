// Imprime en JSON la matriz QR de cada texto recibido como argumento,
// codificada con el paquete `qr` (el mismo del panel administrativo).
// Uso: dart run bin/matrices.dart <nivel L|M|Q|H> <texto> [texto…]
import 'dart:convert';
import 'dart:io';

import 'package:qr/qr.dart';

void main(List<String> args) {
  if (args.length < 2) {
    stderr.writeln('Uso: dart run bin/matrices.dart <L|M|Q|H> <texto>...');
    exit(64);
  }
  final nivel = switch (args.first) {
    'L' => QrErrorCorrectLevel.L,
    'M' => QrErrorCorrectLevel.M,
    'Q' => QrErrorCorrectLevel.Q,
    'H' => QrErrorCorrectLevel.H,
    _ => throw ArgumentError('Nivel de corrección desconocido: ${args.first}'),
  };
  final salida = <String, Object>{};
  for (final texto in args.skip(1)) {
    final codigo = QrCode.fromData(data: texto, errorCorrectLevel: nivel);
    final imagen = QrImage(codigo);
    salida[texto] = <String, Object>{
      'version': codigo.typeNumber,
      'mascara': imagen.maskPattern,
      'filas': <String>[
        for (var r = 0; r < imagen.moduleCount; r++)
          <String>[
            for (var c = 0; c < imagen.moduleCount; c++)
              imagen.isDark(r, c) ? '1' : '0',
          ].join(),
      ],
    };
  }
  stdout.write(jsonEncode(salida));
}
