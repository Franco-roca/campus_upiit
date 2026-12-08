/// Bloqueo de procesamiento del escáner.
///
/// La cámara entrega el mismo código en muchos cuadros seguidos. Este bloqueo,
/// independiente de la configuración de detección de mobile_scanner:
///
/// - deja procesar una sola lectura a la vez (resolver y abrir la ficha);
/// - ignora toda lectura mientras hay una en curso o una ficha abierta;
/// - al liberarse, ignora el último código procesado mientras siga a la vista
///   (cada lectura repetida renueva la espera) y lo vuelve a aceptar cuando
///   lleva [repeatCooldown] sin verse; cualquier otro código se acepta de
///   inmediato.
class QrScanGate {
  QrScanGate({
    this.repeatCooldown = const Duration(seconds: 3),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Duration repeatCooldown;
  final DateTime Function() _clock;

  bool _busy = false;
  String? _lastCode;
  DateTime? _lastSeenAt;

  /// Hay una lectura en proceso o una ficha abierta.
  bool get isBusy => _busy;

  /// Intenta tomar el bloqueo para [code]. Devuelve `false` si hay otra
  /// lectura en curso o si es el mismo código, todavía a la vista.
  bool tryAcquire(String code) {
    if (_busy) return false;
    final now = _clock();
    final at = _lastSeenAt;
    if (code == _lastCode &&
        at != null &&
        now.difference(at) < repeatCooldown) {
      _lastSeenAt = now; // sigue delante de la cámara
      return false;
    }
    _busy = true;
    _lastCode = code;
    return true;
  }

  /// Bloqueo para una entrada manual (deliberada): sin espera de repetición y
  /// sin olvidar el último código de la cámara, que puede seguir a la vista.
  bool tryAcquireManual() {
    if (_busy) return false;
    _busy = true;
    return true;
  }

  /// Libera el bloqueo (ficha cerrada, rechazo mostrado o error).
  void release() {
    _busy = false;
    _lastSeenAt = _clock();
  }

  /// La cámara acaba de reiniciarse: el último código necesita otra vez
  /// [repeatCooldown] sin verse, contados desde ahora y no desde que se liberó
  /// el bloqueo (la cámara puede tardar más que la espera en reanudarse).
  void restartCooldown() {
    if (!_busy && _lastCode != null) _lastSeenAt = _clock();
  }

  /// Olvida el último código (p. ej. al reanudar la app tras un rato).
  void reset() {
    _busy = false;
    _lastCode = null;
    _lastSeenAt = null;
  }
}
