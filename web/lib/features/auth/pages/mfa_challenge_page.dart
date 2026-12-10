import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/status_banner.dart';
import '../services/admin_auth_controller.dart';
import '../services/auth_failure.dart';

/// Pantalla de verificación en dos pasos (2FA / TOTP) solicitada cuando el
/// administrador tiene un factor verificado y la sesión aún está en `aal1`.
class MfaChallengePage extends StatefulWidget {
  const MfaChallengePage({
    super.key,
    required this.authController,
  });

  final AdminAuthController authController;

  @override
  State<MfaChallengePage> createState() => _MfaChallengePageState();
}

class _MfaChallengePageState extends State<MfaChallengePage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _codeController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    try {
      await widget.authController.verifyMfaLoginCode(_codeController.text);
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final profile = widget.authController.profile;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  color: palette.elevatedSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.border),
                ),
                child: ListenableBuilder(
                  listenable: widget.authController,
                  builder: (context, _) {
                    final busy = widget.authController.isBusy;

                    return Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: palette.brandAccent.withValues(
                                  alpha: 0.12,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: palette.brandAccent.withValues(
                                    alpha: 0.3,
                                  ),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.phonelink_lock_outlined,
                                color: palette.brandAccent,
                                size: 22,
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'Verificación en dos pasos',
                            style: textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Hola ${profile?.name ?? 'Administrador'}. Ingresa el código temporal de 6 dígitos generado por tu aplicación autenticadora.',
                            style: textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 20),
                          if (_error != null) ...<Widget>[
                            StatusBanner(
                              message: _error!,
                              tone: BannerTone.danger,
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            controller: _codeController,
                            enabled: !busy,
                            autofocus: true,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: textTheme.titleLarge?.copyWith(
                              letterSpacing: 6,
                            ),
                            inputFormatters: <TextInputFormatter>[
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            onFieldSubmitted: (_) => _verify(),
                            decoration: const InputDecoration(
                              labelText: 'Código de verificación (6 dígitos)',
                              hintText: '000000',
                            ),
                            validator: CampusValidators.validateTotpCode,
                          ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: busy ? null : _verify,
                            child: busy
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: palette.primaryActionFg,
                                    ),
                                  )
                                : const Text('Verificar y acceder'),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: busy
                                ? null
                                : () => widget.authController.signOut(),
                            child: const Text('Cancelar y cerrar sesión'),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
