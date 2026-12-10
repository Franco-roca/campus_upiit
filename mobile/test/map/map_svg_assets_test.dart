import 'package:campus_upiit_mobile/features/map/data/campus_map_views.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

/// Carga desde el bundle y compila con flutter_svg los cinco planos registrados
/// en assets/maps/ (la compilación ocurre en un isolate mediante `compute`).
void main() {
  testWidgets('los cinco SVG se cargan del bundle y compilan con flutter_svg', (tester) async {
    for (final view in CampusMapViews.all) {
      final source = await tester.runAsync(() => rootBundle.loadString(view.asset));
      expect(source, isNotNull, reason: view.id);
      final declared = RegExp(r'<svg[^>]*viewBox="([^"]+)"').firstMatch(source!)!.group(1);
      final vb = view.viewBox;
      expect(declared, '${vb.x.toInt()} ${vb.y.toInt()} ${vb.width.toInt()} ${vb.height.toInt()}');
      // Los comentarios de cabecera mencionan estas etiquetas; se ignoran.
      final markup = source.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
      expect(markup.contains('<style'), isFalse, reason: view.id);
      expect(markup.contains('<pattern'), isFalse, reason: view.id);

      final bytes = await tester.runAsync(() => SvgAssetLoader(view.asset).loadBytes(null));
      expect(bytes, isNotNull, reason: view.id);
      expect(bytes!.lengthInBytes, greaterThan(1000), reason: view.id);
    }
  });
}
