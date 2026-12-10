import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env_config.dart';
import '../../../core/config/supabase_initializer.dart';
import '../models/user_profile.dart';
import 'auth_failure.dart';

enum RegistrationOutcome {
  signedIn,
  confirmationRequired,
}

/// Controlador central de sesión, registro, recuperación de contraseña y perfil.
///
/// Cumple íntegramente el flujo de seguridad del Sprint 1:
/// - Envía `name` en `options.data` durante el registro.
/// - Consulta `public.profiles` tras autenticar.
/// - Verifica `profile.active == true` antes de conceder acceso.
/// - Modifica exclusivamente la columna `name` al editar perfil.
/// - Cancela suscripciones Realtime registradas al cerrar sesión.
class AuthController extends ChangeNotifier {
  UserProfile? _profile;
  bool _initializing = true;
  bool _busy = false;
  bool _passwordRecoveryPending = false;
  StreamSubscription<AuthState>? _authSubscription;

  final List<Future<void> Function()> _signOutCleanups =
      <Future<void> Function()>[];

  // Almacén en memoria utilizado únicamente mientras `.env` no tenga credenciales reales.
  final Map<String, _LocalAccount> _localAccounts = <String, _LocalAccount>{
    'visitante@campus.test': _LocalAccount(
      id: '00000000-0000-4000-8000-000000000001',
      name: 'Visitante UPIIT',
      email: 'visitante@campus.test',
      password: 'password123',
      role: 'visitor',
      active: true,
      createdAt: DateTime(2026, 12, 1),
    ),
  };

  UserProfile? get profile => _profile;
  bool get isInitializing => _initializing;
  bool get isBusy => _busy;
  bool get isAuthenticated => _profile != null;
  bool get isPasswordRecoveryPending => _passwordRecoveryPending;

  void registerSignOutCleanup(Future<void> Function() cleanup) {
    if (!_signOutCleanups.contains(cleanup)) {
      _signOutCleanups.add(cleanup);
    }
  }

  void unregisterSignOutCleanup(Future<void> Function() cleanup) {
    _signOutCleanups.remove(cleanup);
  }

  Future<void> initialize() async {
    _initializing = true;
    notifyListeners();

    if (!SupabaseInitializer.isReady) {
      _initializing = false;
      notifyListeners();
      return;
    }

    final supabase = SupabaseInitializer.client;

    _authSubscription = supabase.auth.onAuthStateChange.listen((authState) {
      final event = authState.event;
      if (event == AuthChangeEvent.passwordRecovery) {
        _passwordRecoveryPending = true;
        notifyListeners();
      } else if (event == AuthChangeEvent.signedOut) {
        _profile = null;
        _passwordRecoveryPending = false;
        notifyListeners();
      }
    });

    try {
      final session = supabase.auth.currentSession;
      if (session != null) {
        await _loadAndValidateCurrentProfile();
      }
    } catch (_) {
      await _safeSupabaseSignOut();
      _profile = null;
    } finally {
      _initializing = false;
      notifyListeners();
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    _setBusy(true);

    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 280));
        final account = _localAccounts[cleanEmail];
        if (account == null || account.password != password) {
          throw const AuthFailure(
            'El correo electrónico o la contraseña no coinciden.',
          );
        }
        if (!account.active) {
          throw const AuthFailure(
            'Tu cuenta se encuentra desactivada. Acude al área administrativa.',
          );
        }
        _profile = account.toProfile();
        notifyListeners();
        return;
      }

      final supabase = SupabaseInitializer.client;
      await supabase.auth.signInWithPassword(
        email: cleanEmail,
        password: password,
      );

      try {
        await _loadAndValidateCurrentProfile();
      } catch (profileError) {
        await _safeSupabaseSignOut();
        _profile = null;
        rethrow;
      }
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  Future<RegistrationOutcome> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();

    if (cleanName.isEmpty) {
      throw const AuthFailure('Ingresa tu nombre para crear la cuenta.');
    }

    _setBusy(true);
    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 320));
        if (_localAccounts.containsKey(cleanEmail)) {
          throw const AuthFailure(
            'Ya existe una cuenta asociada a este correo electrónico.',
          );
        }
        final created = _LocalAccount(
          id: 'local-${DateTime.now().millisecondsSinceEpoch}',
          name: cleanName,
          email: cleanEmail,
          password: password,
          role: 'visitor',
          active: true,
          createdAt: DateTime.now(),
        );
        _localAccounts[cleanEmail] = created;
        _profile = created.toProfile();
        notifyListeners();
        return RegistrationOutcome.signedIn;
      }

      final supabase = SupabaseInitializer.client;
      final response = await supabase.auth.signUp(
        email: cleanEmail,
        password: password,
        emailRedirectTo: EnvConfig.authRedirectUrl,
        data: <String, dynamic>{'name': cleanName},
      );

      if (response.session == null) {
        return RegistrationOutcome.confirmationRequired;
      }

      await _loadAndValidateCurrentProfile();
      return RegistrationOutcome.signedIn;
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> updateDisplayName(String newName) async {
    final cleanName = newName.trim();
    if (cleanName.isEmpty) {
      throw const AuthFailure('El nombre no puede quedar vacío.');
    }

    final current = _profile;
    if (current == null) {
      throw const AuthFailure('Inicia sesión nuevamente para continuar.');
    }

    _setBusy(true);
    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 220));
        final account = _localAccounts[current.email];
        if (account != null) {
          account.name = cleanName;
        }
        _profile = current.copyWith(name: cleanName);
        notifyListeners();
        return;
      }

      final supabase = SupabaseInitializer.client;
      final user = supabase.auth.currentUser;
      if (user == null) {
        throw const AuthFailure('Tu sesión expiró. Inicia sesión de nuevo.');
      }

      // Únicamente se envía `name`, respetando los permisos a nivel de columna de PostgreSQL.
      final updated = await supabase
          .from('profiles')
          .update(<String, dynamic>{'name': cleanName})
          .eq('id', user.id)
          .select('id, name')
          .single();

      final confirmedName =
          (updated['name'] as String?)?.trim() ?? cleanName;
      _profile = current.copyWith(name: confirmedName);
      notifyListeners();
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> requestPasswordReset(String email) async {
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty) {
      throw const AuthFailure('Ingresa tu correo electrónico.');
    }

    _setBusy(true);
    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 280));
        return;
      }

      final supabase = SupabaseInitializer.client;
      await supabase.auth.resetPasswordForEmail(
        cleanEmail,
        redirectTo: EnvConfig.authRedirectUrl,
      );
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> updatePassword(String newPassword) async {
    if (newPassword.length < 6) {
      throw const AuthFailure(
        'La nueva contraseña debe tener al menos 6 caracteres.',
      );
    }

    _setBusy(true);
    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 240));
        final current = _profile;
        if (current != null && _localAccounts.containsKey(current.email)) {
          _localAccounts[current.email]!.password = newPassword;
        }
        _passwordRecoveryPending = false;
        notifyListeners();
        return;
      }

      final supabase = SupabaseInitializer.client;
      await supabase.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      _passwordRecoveryPending = false;
      if (_profile == null && supabase.auth.currentSession != null) {
        await _loadAndValidateCurrentProfile();
      } else {
        notifyListeners();
      }
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  void cancelPasswordRecoveryMode() {
    if (!_passwordRecoveryPending) return;
    _passwordRecoveryPending = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    _setBusy(true);
    try {
      for (final cleanup in List<Future<void> Function()>.from(
        _signOutCleanups,
      )) {
        try {
          await cleanup();
        } catch (_) {}
      }

      if (SupabaseInitializer.isReady) {
        await SupabaseInitializer.client.auth.signOut();
      }

      _profile = null;
      _passwordRecoveryPending = false;
      notifyListeners();
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _loadAndValidateCurrentProfile() async {
    final supabase = SupabaseInitializer.client;
    final userResponse = await supabase.auth.getUser();
    final user = userResponse.user;

    if (user == null) {
      throw const AuthFailure('No fue posible verificar tu sesión.');
    }

    final row = await supabase
        .from('profiles')
        .select('id, name, role, active, created_at')
        .eq('id', user.id)
        .maybeSingle();

    if (row == null) {
      throw const AuthFailure(
        'No fue posible recuperar la información de tu perfil.',
      );
    }

    final loaded = UserProfile.fromMap(
      row,
      email: user.email ?? '',
    );

    if (!loaded.active) {
      await _safeSupabaseSignOut();
      throw const AuthFailure(
        'Tu cuenta se encuentra desactivada. Acude al área administrativa.',
      );
    }

    if (loaded.role != 'visitor' && loaded.role != 'admin') {
      await _safeSupabaseSignOut();
      throw const AuthFailure('El tipo de cuenta no es reconocido.');
    }

    _profile = loaded;
    notifyListeners();
  }

  Future<void> _safeSupabaseSignOut() async {
    if (!SupabaseInitializer.isReady) return;
    try {
      await SupabaseInitializer.client.auth.signOut();
    } catch (_) {}
  }

  void _setBusy(bool value) {
    _busy = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}

class _LocalAccount {
  _LocalAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.password,
    required this.role,
    required this.active,
    required this.createdAt,
  });

  final String id;
  String name;
  final String email;
  String password;
  final String role;
  final bool active;
  final DateTime createdAt;

  UserProfile toProfile() {
    return UserProfile(
      id: id,
      name: name,
      email: email,
      role: role,
      active: active,
      createdAt: createdAt,
    );
  }
}
