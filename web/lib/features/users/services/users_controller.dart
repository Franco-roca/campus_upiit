import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_initializer.dart';
import '../models/managed_user.dart';

/// Controlador de gestión de usuarios (`public.profiles`).
///
/// Utiliza las funciones RPC seguras definidas en
/// `supabase/migrations/008_user_administration.sql` (`admin_list_users` y
/// `admin_update_user`). Si la migración aún no se ha aplicado en Supabase,
/// realiza una lectura de respaldo sobre `public.profiles` e informa claramente
/// qué archivo SQL debe ejecutarse.
class UsersController extends ChangeNotifier {
  List<ManagedUser> _users = <ManagedUser>[];
  bool _loading = false;
  bool _saving = false;
  bool _rpcMissing = false;
  String? _errorMessage;

  List<ManagedUser> get users => List<ManagedUser>.unmodifiable(_users);
  bool get isLoading => _loading;
  bool get isSaving => _saving;
  bool get isRpcMissing => _rpcMissing;
  String? get errorMessage => _errorMessage;

  Future<void> refresh() async {
    _loading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      if (!SupabaseInitializer.isReady) {
        if (_users.isEmpty) {
          _users = _buildDemoUsers();
        }
        _rpcMissing = false;
        _errorMessage = null;
        return;
      }

      final supabase = SupabaseInitializer.client;
      try {
        final rpcResult = await supabase.rpc('admin_list_users');
        _users = (rpcResult as List<dynamic>)
            .whereType<Map<String, dynamic>>()
            .map(ManagedUser.fromMap)
            .toList();
        _rpcMissing = false;
        _errorMessage = null;
      } on PostgrestException catch (error) {
        if (error.code == '42883' || error.code == 'PGRST202') {
          _rpcMissing = true;
          final rows = await supabase
              .from('profiles')
              .select('id, name, role, active, created_at')
              .order('created_at', ascending: false);
          _users = (rows as List<dynamic>)
              .whereType<Map<String, dynamic>>()
              .map(ManagedUser.fromMap)
              .toList();
          _errorMessage = null;
        } else {
          rethrow;
        }
      }
    } on PostgrestException catch (error) {
      _errorMessage = error.code == '42501'
          ? 'Permisos insuficientes para listar los perfiles de usuario.'
          : 'No se pudo consultar la lista de usuarios.';
    } catch (_) {
      _errorMessage = 'Error de conexión al consultar los usuarios.';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> updateUser({
    required ManagedUser target,
    required String currentAdminId,
    String? nextRole,
    bool? nextActive,
  }) async {
    if (target.id == currentAdminId) {
      throw StateError(
        'Por seguridad, no puedes desactivar ni cambiar tu propio rol desde este panel.',
      );
    }

    _saving = true;
    notifyListeners();

    try {
      if (!SupabaseInitializer.isReady) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        _users = _users
            .map(
              (u) => u.id == target.id
                  ? u.copyWith(
                      role: nextRole ?? u.role,
                      active: nextActive ?? u.active,
                    )
                  : u,
            )
            .toList();
        return;
      }

      await SupabaseInitializer.client.rpc(
        'admin_update_user',
        params: <String, dynamic>{
          'p_user_id': target.id,
          'p_role': nextRole,
          'p_active': nextActive,
        },
      );

      await refresh();
    } on PostgrestException catch (error) {
      if (error.code == '42883' || error.code == 'PGRST202') {
        _rpcMissing = true;
        throw StateError(
          'Falta aplicar supabase/migrations/008_user_administration.sql en Supabase SQL Editor para modificar roles o estados.',
        );
      }
      if (error.code == '42501') {
        throw StateError(
          'Solo un administrador activo puede modificar cuentas de usuario.',
        );
      }
      throw StateError(error.message);
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  void clear() {
    _users = <ManagedUser>[];
    _errorMessage = null;
    _rpcMissing = false;
    notifyListeners();
  }

  List<ManagedUser> _buildDemoUsers() {
    final now = DateTime.now();
    return <ManagedUser>[
      ManagedUser(
        id: '00000000-0000-4000-8000-000000000099',
        name: 'Administrador UPIIT',
        email: 'admin@campus.test',
        role: 'admin',
        active: true,
        createdAt: now.subtract(const Duration(days: 15)),
        emailConfirmedAt: now.subtract(const Duration(days: 15)),
        lastSignInAt: now,
      ),
      ManagedUser(
        id: '00000000-0000-4000-8000-000000000001',
        name: 'Visitante UPIIT',
        email: 'visitante@campus.test',
        role: 'visitor',
        active: true,
        createdAt: now.subtract(const Duration(days: 10)),
        emailConfirmedAt: now.subtract(const Duration(days: 10)),
        lastSignInAt: now.subtract(const Duration(hours: 4)),
      ),
    ];
  }
}
