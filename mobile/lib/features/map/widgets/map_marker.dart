import 'package:flutter/material.dart';

/// Marcador de lugar. Su ancla es la punta inferior: quien lo coloca debe poner
/// la esquina inferior central del widget exactamente sobre la coordenada.
///
/// Se dibuja fuera del InteractiveViewer, por eso conserva el mismo tamaño en
/// pantalla con cualquier nivel de zoom.
class MapMarker extends StatelessWidget {
  const MapMarker({
    super.key,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  /// Ancho del área táctil (el pin queda centrado en ella).
  static const double hitWidth = 40;

  static Size pinSize({required bool selected}) =>
      selected ? const Size(34, 44) : const Size(26, 34);

  /// Alto total del widget: la punta queda en el borde inferior.
  static double height({required bool selected}) =>
      pinSize(selected: selected).height;

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pin = pinSize(selected: selected);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: hitWidth,
          height: pin.height,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: CustomPaint(
              size: pin,
              painter: _PinPainter(color: color, selected: selected),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinPainter extends CustomPainter {
  const _PinPainter({required this.color, required this.selected});

  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w / 2;
    final head = Offset(w / 2, r);
    // Gota: círculo superior unido por tangentes a la punta (w/2, h).
    final path = Path()
      ..moveTo(w / 2, h)
      ..cubicTo(w * 0.42, h * 0.80, 0, h * 0.62, 0, r)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..cubicTo(w, h * 0.62, w * 0.58, h * 0.80, w / 2, h)
      ..close();

    if (selected) {
      canvas.drawCircle(
        head,
        r * 1.45,
        Paint()..color = color.withValues(alpha: 0.22),
      );
    }
    canvas.drawShadow(path, const Color(0xFF000000), 2, false);
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFFFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2.5 : 2,
    );
    canvas.drawCircle(
      head,
      r * (selected ? 0.42 : 0.36),
      Paint()..color = const Color(0xFFFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_PinPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.selected != selected;
}
