// Driver de las pruebas de integración: guarda los datos reportados y escribe un
// resumen de tiempos de cuadro por cada `traceAction` (build/<clave>.timeline_summary.json).
import 'package:flutter_driver/flutter_driver.dart' as driver;
import 'package:integration_test/integration_test_driver.dart';

Future<void> main() {
  return integrationDriver(
    responseDataCallback: (Map<String, dynamic>? data) async {
      if (data == null) return;
      for (final clave in <String>['zoom_desplazamiento_pellizco', 'cambios_de_plano']) {
        final traza = data[clave];
        if (traza is Map<String, dynamic>) {
          final resumen = driver.TimelineSummary.summarize(driver.Timeline.fromJson(traza));
          await resumen.writeTimelineToFile(clave, pretty: true, includeSummary: true);
          data.remove(clave);
        }
      }
      await writeResponseData(data);
    },
  );
}
