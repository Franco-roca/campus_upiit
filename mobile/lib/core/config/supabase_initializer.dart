import 'package:supabase_flutter/supabase_flutter.dart';

import 'env_config.dart';

/// Gestiona la inicialización compartida del cliente oficial de Supabase.
class SupabaseInitializer {
  SupabaseInitializer._();

  static bool _initialized = false;

  static bool get isReady => _initialized;

  static SupabaseClient get client {
    if (!_initialized) {
      throw StateError(
        'Supabase no ha sido inicializado. Verifica el archivo .env.',
      );
    }
    return Supabase.instance.client;
  }

  /// Inicializa Supabase únicamente cuando existen credenciales reales en `.env`.
  static Future<void> ensureInitialized() async {
    if (_initialized) return;
    await EnvConfig.load();

    if (!EnvConfig.isBackendConfigured) {
      return;
    }

    await Supabase.initialize(
      url: EnvConfig.supabaseUrl,
      publishableKey: EnvConfig.supabasePublishableKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
      ),
    );
    _initialized = true;
  }
}
