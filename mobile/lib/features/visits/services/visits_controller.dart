import 'package:flutter/foundation.dart';

import '../data/visit_repository.dart';
import '../models/visit.dart';
import '../models/visit_registration.dart';

/// Estado de registro e historial de visitas del usuario de la sesión actual.
///
/// Igual que [PlacesController], un contador de sesión descarta cualquier
/// respuesta iniciada antes de [endSession] o de un cambio de usuario: no
/// restaura historial, errores ni resultados de una sesión anterior.
class VisitsController extends ChangeNotifier {
  VisitsController({required this.repository, this.pageSize = 20});

  final VisitRepository repository;
  final int pageSize;

  int _session = 0;

  /// Aumenta con cada recarga: una página adicional pedida antes se descarta.
  int _historyRequest = 0;

  /// Qué repetirá [retry]: la página adicional o la primera página.
  bool _pageFailed = false;
  String? _userId;
  List<Visit> _history = <Visit>[];
  bool _loading = false;
  bool _loadingMore = false;
  bool _loadedOnce = false;
  bool _hasMore = false;
  String? _historyError;
  int _pendingRegistrations = 0;
  VisitRegistration? _lastRegistration;
  bool _disposed = false;

  String? get userId => _userId;
  List<Visit> get history => List<Visit>.unmodifiable(_history);
  bool get isLoading => _loading;
  bool get isLoadingMore => _loadingMore;
  bool get hasLoaded => _loadedOnce;
  bool get hasMore => _hasMore;
  String? get historyError => _historyError;
  bool get isRegistering => _pendingRegistrations > 0;

  /// Último resultado de [register] en esta sesión (creado, duplicado o error).
  VisitRegistration? get lastRegistration => _lastRegistration;
  String? get registrationError => switch (_lastRegistration) {
    VisitRegistrationFailed(:final failure) => failure.userMessage,
    _ => null,
  };

  // ---------------------------------------------------------------------------
  // Sesión
  // ---------------------------------------------------------------------------

  /// Activa el usuario de la sesión; si cambia, descarta el estado anterior.
  void startSession(String userId) {
    if (userId == _userId) return;
    _reset();
    _userId = userId;
    _notify();
  }

  /// Cierre de sesión: limpia el estado y los datos locales del repositorio.
  /// Compatible con `AuthController.registerSignOutCleanup`.
  Future<void> endSession() async {
    _reset();
    _userId = null;
    _notify();
    await repository.clearLocalData();
  }

  void _reset() {
    _session++;
    _history = <Visit>[];
    _loading = false;
    _loadingMore = false;
    _loadedOnce = false;
    _hasMore = false;
    _historyError = null;
    _pendingRegistrations = 0;
    _lastRegistration = null;
  }

  // ---------------------------------------------------------------------------
  // Historial
  // ---------------------------------------------------------------------------

  /// Carga (o recarga) la primera página.
  Future<void> loadHistory() async {
    if (_userId == null || _loading) return;
    final session = _session;
    _historyRequest++;
    _loadingMore = false;
    _loading = true;
    _historyError = null;
    _notify();
    try {
      final page = await repository.fetchHistory(limit: pageSize);
      if (session != _session) return;
      _history = page.visits;
      _hasMore = page.hasMore;
    } catch (error) {
      if (session != _session) return;
      _historyError = _failureOf(error).userMessage;
      _pageFailed = false;
    } finally {
      if (session == _session) {
        _loading = false;
        _loadedOnce = true;
        _notify();
      }
    }
  }

  /// Agrega la página siguiente; si falla conserva lo ya cargado.
  Future<void> loadMore() async {
    if (!_hasMore || _loading || _loadingMore || _history.isEmpty) return;
    final session = _session;
    final request = _historyRequest;
    bool stale() => session != _session || request != _historyRequest;
    _loadingMore = true;
    _historyError = null;
    _notify();
    try {
      final page = await repository.fetchHistory(
        limit: pageSize,
        after: _history.last,
      );
      if (stale()) return;
      _history = <Visit>[..._history, ...page.visits];
      _hasMore = page.hasMore;
    } catch (error) {
      if (stale()) return;
      _historyError = _failureOf(error).userMessage;
      _pageFailed = true;
    } finally {
      if (!stale()) {
        _loadingMore = false;
        _notify();
      }
    }
  }

  /// Repite la operación de historial que falló.
  Future<void> retry() =>
      _pageFailed && _history.isNotEmpty ? loadMore() : loadHistory();

  // ---------------------------------------------------------------------------
  // Registro
  // ---------------------------------------------------------------------------

  /// Registra una visita del usuario de la sesión. Nunca lanza.
  ///
  /// Devuelve `null` si la sesión terminó o cambió antes de la respuesta: el
  /// llamador no debe mostrar ningún aviso en ese caso.
  Future<VisitRegistration?> register(
    String placeId,
    VisitMethod method,
  ) async {
    if (_userId == null) {
      _lastRegistration = const VisitRegistrationFailed(
        VisitFailure(VisitFailureReason.notAuthenticated),
      );
      _notify();
      return _lastRegistration;
    }
    final session = _session;
    _pendingRegistrations++;
    _notify();

    VisitRegistration result;
    try {
      result = await repository.registerVisit(
        placeId: placeId,
        method: method,
      );
    } catch (error) {
      result = VisitRegistrationFailed(_failureOf(error));
    }
    if (session != _session) return null;

    _pendingRegistrations--;
    _lastRegistration = result;
    if (result is VisitRegistered && _loadedOnce) {
      _history = <Visit>[result.visit, ..._history];
    }
    _notify();
    return result;
  }

  static VisitFailure _failureOf(Object error) => error is VisitFailure
      ? error
      : const VisitFailure(VisitFailureReason.unknown);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
