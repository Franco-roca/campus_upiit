import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_initializer.dart';
import '../models/visit_stats.dart';
import 'campus_clock.dart';

export '../models/visit_stats.dart';

/// Llama a `admin_visit_stats(p_from, p_to)` con fechas `YYYY-MM-DD`.
typedef VisitStatsQuery = Future<Object?> Function(String from, String to);

/// Estadísticas de visitas del periodo seleccionado, calculadas en PostgreSQL
/// por la RPC administrativa `admin_visit_stats` (sin límite de filas ni
/// agregaciones en el cliente).
///
/// Cada consulta lleva un número: una respuesta de un periodo anterior o de
/// antes de [clear] (cierre de sesión) se descarta.
class StatsController extends ChangeNotifier {
  StatsController({
    @visibleForTesting VisitStatsQuery? query,
    @visibleForTesting DateTime Function()? now,
  })  : _queryOverride = query,
        _now = now ?? DateTime.now;

  static const List<int> presets = <int>[7, 30, 90];
  static const int defaultDays = 30;

  final VisitStatsQuery? _queryOverride;
  final DateTime Function() _now;

  int _request = 0;
  StatsPeriod? _period;
  VisitStats? _stats;
  bool _loading = false;
  String? _errorMessage;
  bool _disposed = false;

  /// Sin Supabase configurado no hay estadísticas reales; nunca se simulan.
  bool get isDemo => _queryOverride == null && !SupabaseInitializer.isReady;
  StatsPeriod get period => _period ??= StatsPeriod.lastDays(defaultDays, today);
  VisitStats? get stats => _stats;
  bool get isLoading => _loading;
  String? get errorMessage => _errorMessage;

  /// Hoy en America/Mexico_City (base IANA del navegador).
  DateTime get today => campusDate(_now());

  Future<void> selectPreset(int days) => _load(StatsPeriod.lastDays(days, today));

  /// Rango personalizado con ambos días incluidos (máximo 366).
  Future<void> selectRange(DateTime first, DateTime last) =>
      _load(StatsPeriod.inclusive(first, last));

  /// Vuelve a consultar el periodo actual (también es el reintento).
  Future<void> refresh() => _load(period);

  /// Cierre de sesión: descarta datos y cualquier respuesta pendiente.
  void clear() {
    _request++;
    _period = null;
    _stats = null;
    _loading = false;
    _errorMessage = null;
    _notify();
  }

  Future<void> _load(StatsPeriod next) async {
    final request = ++_request;
    _period = next;
    _stats = null;
    _errorMessage = null;
    if (!next.isValid) {
      _loading = false;
      _errorMessage = 'Elige un periodo de 1 a ${StatsPeriod.maxDays} días.';
      _notify();
      return;
    }
    if (isDemo) {
      _loading = false;
      _notify();
      return;
    }
    _loading = true;
    _notify();

    VisitStats? result;
    String? error;
    try {
      final raw = await _query(StatsPeriod.iso(next.from), StatsPeriod.iso(next.to));
      result = VisitStats.fromJson(raw, next);
    } catch (e) {
      error = messageFor(e);
    }
    if (request != _request) return; // otro periodo o cierre de sesión
    _stats = result;
    _errorMessage = error;
    _loading = false;
    _notify();
  }

  Future<Object?> _query(String from, String to) =>
      (_queryOverride ??
          (f, t) => SupabaseInitializer.client.rpc(
                'admin_visit_stats',
                params: <String, dynamic>{'p_from': f, 'p_to': t},
              ))(from, to).timeout(const Duration(seconds: 20));

  /// Mensaje para el administrador; nunca muestra el texto SQL.
  static String messageFor(Object error) => switch (error) {
        PostgrestException(code: '42501') =>
          'Permisos insuficientes: se requiere un administrador activo.',
        PostgrestException(code: '28000') =>
          'Tu sesión expiró. Inicia sesión de nuevo.',
        PostgrestException(:final code?) when code.startsWith('PGRST30') =>
          'Tu sesión expiró. Inicia sesión de nuevo.',
        PostgrestException(code: '22004' || '22023' || '54000') =>
          'Periodo no válido: elige de 1 a ${StatsPeriod.maxDays} días.',
        PostgrestException(:final code?) when RegExp(r'^2\d\d$').hasMatch(code) =>
          'El servidor devolvió estadísticas con un formato inesperado.',
        PostgrestException() => 'No se pudieron consultar las estadísticas.',
        FormatException() =>
          'El servidor devolvió estadísticas con un formato inesperado.',
        _ => 'Error de conexión al consultar estadísticas.',
      };

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
