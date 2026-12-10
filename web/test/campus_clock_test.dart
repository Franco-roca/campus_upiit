// America/Mexico_City. En la VM de `flutter test` se prueban las reglas
// (campus_clock_rules.dart). La implementación del navegador (Intl, base IANA)
// se comprobó con estos mismos instantes compilando campus_clock.dart con
// `dart compile js` y ejecutándolo en Node.
import 'package:campus_upiit_web/features/stats/services/campus_clock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('límites de día en America/Mexico_City, con y sin horario de verano', () {
    final casos = <String, String>{
      '2026-12-08T05:59:59Z': '2026-12-07', // sin horario de verano (desde oct. 2022)
      '2026-12-08T06:00:00Z': '2026-12-08',
      '2030-12-01T05:59:59Z': '2030-11-30',
      '2021-07-01T04:59:59Z': '2021-06-30', // horario de verano, UTC−5
      '2021-07-01T05:00:00Z': '2021-07-01',
      '2021-04-04T07:59:59Z': '2021-04-04', // aún UTC−6: 01:59 del 4 de abril
      '2021-04-05T04:59:59Z': '2021-04-04', // ya UTC−5: 23:59 del 4 de abril
      '2022-10-30T05:30:00Z': '2022-10-30', // 00:30 UTC−5 antes del fin definitivo
      '2022-10-31T05:59:59Z': '2022-10-30', // 23:59 UTC−6 tras el fin
    };
    casos.forEach((instante, fecha) {
      final d = campusDate(DateTime.parse(instante));
      expect('${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}', fecha,
          reason: instante);
      expect(d.isUtc, isTrue);
    });
  });
}
