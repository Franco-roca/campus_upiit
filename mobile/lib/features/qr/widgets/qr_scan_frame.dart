import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Marco de encuadre sobre la vista de la cámara: oscurece el exterior y
/// dibuja esquinas alrededor del área donde colocar el código.
class QrScanFrame extends StatelessWidget {
  const QrScanFrame({super.key, required this.color, this.active = true});

  /// Color de las esquinas (acento de la marca).
  final Color color;

  /// Con la cámara activa el marco se ve completo; si no, más tenue.
  final bool active;

  /// Lado del recuadro para un área disponible de [size].
  static double sideFor(Size size) =>
      math.min(260, math.min(size.width, size.height) * 0.68);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final side = sideFor(size);
        return CustomPaint(
          key: const ValueKey<String>('qr-scan-frame'),
          size: size,
          painter: _FramePainter(
            window: Rect.fromCenter(
              center: size.center(Offset.zero),
              width: side,
              height: side,
            ),
            color: active ? color : color.withValues(alpha: 0.45),
          ),
        );
      },
    );
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter({required this.window, required this.color});

  final Rect window;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final ventana = RRect.fromRectAndRadius(window, const Radius.circular(18));
    final fuera = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(ventana);
    canvas.drawPath(fuera, Paint()..color = const Color(0x8C000000));

    final trazo = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final largo = window.width * 0.18;
    const r = 18.0;
    final l = window.left, t = window.top, rr = window.right, b = window.bottom;
    for (final esquina in <Path>[
      Path()
        ..moveTo(l, t + largo)
        ..lineTo(l, t + r)
        ..arcToPoint(Offset(l + r, t), radius: const Radius.circular(r))
        ..lineTo(l + largo, t),
      Path()
        ..moveTo(rr - largo, t)
        ..lineTo(rr - r, t)
        ..arcToPoint(Offset(rr, t + r), radius: const Radius.circular(r))
        ..lineTo(rr, t + largo),
      Path()
        ..moveTo(rr, b - largo)
        ..lineTo(rr, b - r)
        ..arcToPoint(Offset(rr - r, b), radius: const Radius.circular(r))
        ..lineTo(rr - largo, b),
      Path()
        ..moveTo(l + largo, b)
        ..lineTo(l + r, b)
        ..arcToPoint(Offset(l, b - r), radius: const Radius.circular(r))
        ..lineTo(l, b - largo),
    ]) {
      canvas.drawPath(esquina, trazo);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.window != window || old.color != color;
}
