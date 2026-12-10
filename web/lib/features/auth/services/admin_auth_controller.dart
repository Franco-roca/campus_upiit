import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/env_config.dart';
import '../../../core/config/supabase_initializer.dart';
import '../models/admin_profile.dart';
import 'auth_failure.dart';

/// Información de un factor TOTP recién generado para vincularlo en una app
/// autenticadora (Google Authenticator, Authy, etc.).
class MfaEnrollmentData {
  const MfaEnrollmentData({
    required this.factorId,
    required this.totpUri,
    required this.secret,
  });

  final String factorId;
  final String totpUri;
  final String secret;
}

/// Factor 2FA verificado del administrador actual.
class MfaFactorSummary {
  const MfaFactorSummary({
    required this.id,
    required this.friendlyName,
    required this.createdAt,
  });

  final String id;
  final String friendlyName;
  final DateTime createdAt;
}

/// Controlador de autenticación administrativa para el Panel Web.
///
/// Garantiza:
/// 1. Inicio de sesión con correo y contraseña.
/// 2. Validación estricta de `role == 'admin'` y `active == true` en `public.profiles`.
/// 3. Soporte completo para autenticación en dos pasos (2FA / MFA TOTP nativo de Supabase).
/// 4. Re-verificación de contraseña sin degradar la sesión `aal2`.
/// 5. Limpieza automática de canales Realtime al cerrar sesión.
class AdminAuthController extends ChangeNotifier {
  AdminProfile? _profile;
  bool _initializing = true;
  bool _busy = false;
  bool _passwordRecoveryPending = false;
  bool _mfaChallengePending = false;
  String? _pendingMfaFactorId;
  List<MfaFactorSummary> _verifiedFactors = <MfaFactorSummary>[];

  StreamSubscription<AuthState>? _authSubscription;
  final List<Future<void> Function()> _signOutCleanups =
      <Future<void> Function()>[];

  // Modo demostración local únicamente cuando web/.env tiene valores de plantilla.
  final Map<String, _DemoAccount> _demoAccounts = <String, _DemoAccount>{
    'admin@campus.test': _DemoAccount(
      id: '00000000-0000-4000-8000-000000000099',
      name: 'Administrador UPIIT',
      email: 'admin@campus.test',
      password: 'Admin123!',
      role: 'admin',
      active: true,
      createdAt: DateTime(2026, 12, 1),
    ),
    'visitante@campus.test': _DemoAccount(
      id: '00000000-0000-4000-8000-000000000001',
      name: 'Visitante UPIIT',
      email: 'visitante@campus.test',
      password: 'Visitante123!',
      role: 'visitor',
      active: true,
      createdAt: DateTime(2026, 12, 1),
    ),
  };
  bool _demoMfaEnabled = false;
  String? _demoPendingMfaSecret;

  AdminProfile? get profile => _profile;
  bool get isInitializing => _initializing;
  bool get isBusy => _busy;
  bool get isAuthenticated => _profile != null;
  bool get isPasswordRecoveryPending => _passwordRecoveryPending;
  bool get isMfaChallengePending => _mfaChallengePending;
  bool get hasMfaEnabled => _verifiedFactors.isNotEmpty;
  List<MfaFactorSummary> get verifiedFactors =>
      List<MfaFactorSummary>.unmodifiable(_verifiedFactors);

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
      if (authState.event == AuthChangeEvent.passwordRecovery) {
        _passwordRecoveryPending = true;
        notifyListeners();
      } else if (authState.event == AuthChangeEvent.signedOut) {
        _profile = null;
        _mfaChallengePending = false;
        _pendingMfaFactorId = null;
        _passwordRecoveryPending = false;
        _verifiedFactors = <MfaFactorSummary>[];
        notifyListeners();
      }
    });

    try {
      final session = supabase.auth.currentSession;
      if (session != null) {
        await _validateSessionAndMfa();
      }
    } catch (_) {
      await _safeSupabaseSignOut();
      _profile = null;
      _mfaChallengePending = false;
      _pendingMfaFactorId = null;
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
        await Future<void>.delayed(const Duration(milliseconds: 250));
        final account = _demoAccounts[cleanEmail];
        if (account == null || account.password != password) {
          throw const AuthFailure('Correo electrónico o contraseña incorrectos.');
        }
        if (!account.active) {
          throw const AuthFailure(
            'Tu cuenta se encuentra desactivada. Contacta al responsable del sistema.',
          );
        }
        if (account.role != 'admin') {
          throw const AuthFailure(
            'Acceso denegado: este panel web es exclusivo para administradores.',
          );
        }
        _profile = account.toProfile();
        if (_demoMfaEnabled) {
          _mfaChallengePending = true;
          _pendingMfaFactorId = 'demo-totp-factor';
        } else {
          _mfaChallengePending = false;
          _pendingMfaFactorId = null;
        }
        notifyListeners();
        return;
      }

      final supabase = SupabaseInitializer.client;
      await supabase.auth.signInWithPassword(
        email: cleanEmail,
        password: password,
      );

      try {
        await _validateSessionAndMfa();
      } catch (_) {
        await _safeSupabaseSignOut();
        _profile = null;
        _mfaChallengePending = false;
        _pendingMfaFactorId = null;
        rethrow;
      }
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  /// Verifica el código TOTP de 6 dígitos durante el inicio de sesión (`aal1 -> aal2`).
  Future<void> verifyMfaLoginCode(String code) async {
    final cleanCode = code.trim().replaceAll(' ', '');
    if (!RegExp(r'^\d{6}$').hasMatch(cleanCode)) {
      throw const AuthFailure('Ingresa un código válido de 6 dígitos.');
    }

    _setBusy(true);
    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        if (cleanCode == '000000') {
          throw const AuthFailure('El código 2FA ingresado no es válido.');
        }
        _mfaChallengePending = false;
        _pendingMfaFactorId = null;
        notifyListeners();
        return;
      }

      final factorId = _pendingMfaFactorId;
      if (factorId == null) {
        throw const AuthFailure(
          'No se encontró un factor 2FA activo para verificar.',
        );
      }

      final supabase = SupabaseInitializer.client;
      await supabase.auth.mfa.challengeAndVerify(
        factorId: factorId,
        code: cleanCode,
      );

      _mfaChallengePending = false;
      _pendingMfaFactorId = null;
      await refreshMfaFactors();
      notifyListeners();
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  /// Inicia la vinculación de un nuevo factor 2FA TOTP.
  Future<MfaEnrollmentData> beginTotpEnrollment({
    String friendlyName = 'Autenticador Web UPIIT',
  }) async {
    _setBusy(true);
    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 220));
        const secret = 'JBSWY3DPEHPK3PXP';
        _demoPendingMfaSecret = secret;
        final email = _profile?.email ?? 'admin@campus.test';
        return MfaEnrollmentData(
          factorId: 'demo-totp-factor',
          totpUri:
              'otpauth://totp/Campus%20UPIIT%20Admin:$email?secret=$secret&issuer=Campus%20UPIIT%20Admin',
          secret: secret,
        );
      }

      final supabase = SupabaseInitializer.client;
      final response = await supabase.auth.mfa.enroll(
        factorType: FactorType.totp,
        issuer: 'Campus UPIIT Admin',
        friendlyName: friendlyName,
      );

      final totp = response.totp;
      if (totp == null) {
        throw const AuthFailure(
          'El servidor no devolvió los datos TOTP para configurar 2FA.',
        );
      }

      return MfaEnrollmentData(
        factorId: response.id,
        totpUri: totp.uri,
        secret: totp.secret,
      );
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  /// Confirma la activación del factor 2FA con el primer código generado por la app.
  Future<void> confirmTotpEnrollment({
    required String factorId,
    required String code,
  }) async {
    final cleanCode = code.trim().replaceAll(' ', '');
    if (!RegExp(r'^\d{6}$').hasMatch(cleanCode)) {
      throw const AuthFailure('Ingresa el código de 6 dígitos de tu autenticador.');
    }

    _setBusy(true);
    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        if (_demoPendingMfaSecret == null) {
          throw const AuthFailure('No hay una vinculación 2FA pendiente.');
        }
        _demoMfaEnabled = true;
        _demoPendingMfaSecret = null;
        _verifiedFactors = <MfaFactorSummary>[
          MfaFactorSummary(
            id: factorId,
            friendlyName: 'Autenticador Web UPIIT (Demo)',
            createdAt: DateTime.now(),
          ),
        ];
        notifyListeners();
        return;
      }

      final supabase = SupabaseInitializer.client;
      await supabase.auth.mfa.challengeAndVerify(
        factorId: factorId,
        code: cleanCode,
      );
      await refreshMfaFactors();
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  /// Desactiva un factor 2FA verificando antes la contraseña actual del administrador.
  Future<void> removeTotpFactor({
    required String factorId,
    required String currentPassword,
  }) async {
    _setBusy(true);
    try {
      await verifyCurrentPassword(currentPassword);

      if (!SupabaseInitializer.isReady) {
        _demoMfaEnabled = false;
        _verifiedFactors = <MfaFactorSummary>[];
        notifyListeners();
        return;
      }

      final supabase = SupabaseInitializer.client;
      final aal = supabase.auth.mfa.getAuthenticatorAssuranceLevel();
      if (aal.currentLevel != AuthenticatorAssuranceLevels.aal2) {
        throw const AuthFailure(
          'Por seguridad, cierra sesión e inicia con tu código 2FA antes de desactivarlo.',
        );
      }

      await supabase.auth.mfa.unenroll(factorId);
      await refreshMfaFactors();
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> refreshMfaFactors() async {
    if (!SupabaseInitializer.isReady) {
      if (!_demoMfaEnabled) {
        _verifiedFactors = <MfaFactorSummary>[];
      }
      notifyListeners();
      return;
    }

    final supabase = SupabaseInitializer.client;
    final factors = await supabase.auth.mfa.listFactors();
    _verifiedFactors = factors.totp
        .map(
          (f) => MfaFactorSummary(
            id: f.id,
            friendlyName: (f.friendlyName ?? '').trim().isEmpty
                ? 'Autenticador TOTP'
                : f.friendlyName!,
            createdAt: f.createdAt,
          ),
        )
        .toList();
    notifyListeners();
  }

  /// Verifica la contraseña actual del administrador sin sobrescribir la sesión `aal2`.
  Future<void> verifyCurrentPassword(String password) async {
    final current = _profile;
    if (current == null) {
      throw const AuthFailure('Tu sesión ha expirado. Inicia sesión de nuevo.');
    }
    if (password.isEmpty) {
      throw const AuthFailure('Ingresa tu contraseña actual para confirmar.');
    }

    if (!SupabaseInitializer.isReady) {
      final account = _demoAccounts[current.email];
      if (account == null || account.password != password) {
        throw const AuthFailure('La contraseña ingresada es incorrecta.');
      }
      return;
    }

    final uri = Uri.parse(
      '${EnvConfig.supabaseUrl}/auth/v1/token?grant_type=password',
    );
    final response = await http.post(
      uri,
      headers: <String, String>{
        'apikey': EnvConfig.supabasePublishableKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode(<String, String>{
        'email': current.email,
        'password': password,
      }),
    );

    if (response.statusCode != 200) {
      throw const AuthFailure('La contraseña ingresada es incorrecta.');
    }
  }

  Future<void> updateDisplayName(String newName) async {
    final cleanName = newName.trim();
    if (cleanName.isEmpty) {
      throw const AuthFailure('El nombre no puede estar vacío.');
    }

    final current = _profile;
    if (current == null) {
      throw const AuthFailure('Tu sesión expiró. Inicia sesión nuevamente.');
    }

    _setBusy(true);
    try {
      if (!SupabaseInitializer.isReady) {
        _demoAccounts[current.email]?.name = cleanName;
        _profile = current.copyWith(name: cleanName);
        notifyListeners();
        return;
      }

      final supabase = SupabaseInitializer.client;
      final updated = await supabase
          .from('profiles')
          .update(<String, dynamic>{'name': cleanName})
          .eq('id', current.id)
          .select('id, name')
          .single();

      final confirmed = (updated['name'] as String?)?.trim() ?? cleanName;
      _profile = current.copyWith(name: confirmed);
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
        await Future<void>.delayed(const Duration(milliseconds: 220));
        return;
      }

      await SupabaseInitializer.client.auth.resetPasswordForEmail(
        cleanEmail,
        redirectTo: EnvConfig.authRedirectUrl,
      );
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> updatePassword({
    required String newPassword,
    String? currentPassword,
  }) async {
    _setBusy(true);
    try {
      if (currentPassword != null) {
        await verifyCurrentPassword(currentPassword);
      }

      if (!SupabaseInitializer.isReady) {
        final current = _profile;
        if (current != null && _demoAccounts.containsKey(current.email)) {
          _demoAccounts[current.email]!.password = newPassword;
        }
        _passwordRecoveryPending = false;
        notifyListeners();
        return;
      }

      final supabase = SupabaseInitializer.client;
      await supabase.auth.updateUser(UserAttributes(password: newPassword));
      _passwordRecoveryPending = false;

      if (_profile == null && supabase.auth.currentSession != null) {
        await _validateSessionAndMfa();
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
      _mfaChallengePending = false;
      _pendingMfaFactorId = null;
      _passwordRecoveryPending = false;
      _verifiedFactors = <MfaFactorSummary>[];
      notifyListeners();
    } catch (error) {
      throw AuthFailure.fromError(error);
    } finally {
      _setBusy(false);
    }
  }

  Future<void> _validateSessionAndMfa() async {
    final supabase = SupabaseInitializer.client;
    final userResponse = await supabase.auth.getUser();
    final user = userResponse.user;

    if (user == null) {
      throw const AuthFailure('No fue posible verificar la sesión actual.');
    }

    final row = await supabase
        .from('profiles')
        .select('id, name, role, active, created_at')
        .eq('id', user.id)
        .maybeSingle();

    if (row == null) {
      throw const AuthFailure(
        'No se encontró el perfil del usuario en la base de datos.',
      );
    }

    final loaded = AdminProfile.fromMap(row, email: user.email ?? '');

    if (!loaded.active) {
      throw const AuthFailure(
        'Tu cuenta administrativa está desactivada.',
      );
    }

    if (!loaded.isAdmin) {
      throw const AuthFailure(
        'Acceso denegado: solo las cuentas con rol administrador pueden usar el panel web.',
      );
    }

    _profile = loaded;

    // Verificar si la cuenta tiene 2FA activo y aún está en nivel aal1.
    final aal = supabase.auth.mfa.getAuthenticatorAssuranceLevel();
    final factorsResponse = await supabase.auth.mfa.listFactors();
    _verifiedFactors = factorsResponse.totp
        .map(
          (f) => MfaFactorSummary(
            id: f.id,
            friendlyName: (f.friendlyName ?? '').trim().isEmpty
                ? 'Autenticador TOTP'
                : f.friendlyName!,
            createdAt: f.createdAt,
          ),
        )
        .toList();

    if (aal.nextLevel == AuthenticatorAssuranceLevels.aal2 &&
        aal.currentLevel != AuthenticatorAssuranceLevels.aal2 &&
        _verifiedFactors.isNotEmpty) {
      _mfaChallengePending = true;
      _pendingMfaFactorId = _verifiedFactors.first.id;
    } else {
      _mfaChallengePending = false;
      _pendingMfaFactorId = null;
    }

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

class _DemoAccount {
  _DemoAccount({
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

  AdminProfile toProfile() {
    return AdminProfile(
      id: id,
      name: name,
      email: email,
      role: role,
      active: active,
      createdAt: createdAt,
    );
  }
}
