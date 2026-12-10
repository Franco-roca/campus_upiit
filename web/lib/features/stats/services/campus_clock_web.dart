import 'dart:js_interop';

@JS('Date')
extension type _JSDate._(JSObject _) implements JSObject {
  external factory _JSDate(JSNumber milliseconds);
}

@JS('Intl.DateTimeFormat')
extension type _DateFormat._(JSObject _) implements JSObject {
  external factory _DateFormat(JSString locale, JSAny options);
  external JSString format(_JSDate date);
}

final _format = _DateFormat(
  'en-CA'.toJS,
  <String, String>{
    'timeZone': 'America/Mexico_City',
    'year': 'numeric',
    'month': '2-digit',
    'day': '2-digit',
  }.jsify()!,
);

/// Fecha en America/Mexico_City según la base IANA del navegador.
DateTime campusDate(DateTime instant) {
  final text = _format.format(_JSDate(instant.millisecondsSinceEpoch.toJS)).toDart;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text);
  if (m == null) throw StateError('Fecha inesperada de Intl.DateTimeFormat: $text');
  return DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}
