import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/status_banner.dart';
import '../../auth/services/admin_auth_controller.dart';
import '../../auth/services/auth_failure.dart';

/// Sección de Seguridad de la Cuenta:
/// - Edición del nombre propio en `public.profiles`.
/// - Cambio de contraseña verificando la contraseña actual.
/// - Activación y gestión de Autenticación en Dos Pasos (2FA / TOTP).
/// - Selección de apariencia (Claro / Oscuro / Sistema).
class SecurityAccountPage extends StatefulWidget {
  const SecurityAccountPage({
    super.key,
    required this.authController,
    required this.preferencesController,
  });

  final AdminAuthController authController;
  final AppPreferencesController preferencesController;

  @override
  State<SecurityAccountPage> createState() => _SecurityAccountPageState();
}

class _SecurityAccountPageState extends State<SecurityAccountPage> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _currentPwdController = TextEditingController();
  final TextEditingController _newPwdController = TextEditingController();
  final TextEditingController _confirmPwdController = TextEditingController();
  final GlobalKey<FormState> _pwdFormKey = GlobalKey<FormState>();

  String? _statusMessage;
  BannerTone _statusTone = BannerTone.success;
  int _pwdScore = 0;

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.authController.profile?.name ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currentPwdController.dispose();
    _newPwdController.dispose();
    _confirmPwdController.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    try {
      await widget.authController.updateDisplayName(_nameController.text);
      if (!mounted) return;
      setState(() {
        _statusMessage = 'Nombre actualizado correctamente.';
        _statusTone = BannerTone.success;
      });
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _statusMessage = failure.message;
        _statusTone = BannerTone.danger;
      });
    }
  }

  Future<void> _changePassword() async {
    if (!(_pwdFormKey.currentState?.validate() ?? false)) return;
    try {
      await widget.authController.updatePassword(
        currentPassword: _currentPwdController.text,
        newPassword: _newPwdController.text,
      );
      _currentPwdController.clear();
      _newPwdController.clear();
      _confirmPwdController.clear();
      if (!mounted) return;
      setState(() {
        _pwdScore = 0;
        _statusMessage = 'Contraseña actualizada con éxito.';
        _statusTone = BannerTone.success;
      });
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _statusMessage = failure.message;
        _statusTone = BannerTone.danger;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.authController,
        widget.preferencesController,
      ]),
      builder: (context, _) {
        final profile = widget.authController.profile;
        final busy = widget.authController.isBusy;

        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Seguridad y cuenta', style: textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Gestiona tu perfil administrativo y contraseña.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                if (_statusMessage != null) ...<Widget>[
                  StatusBanner(message: _statusMessage!, tone: _statusTone),
                  const SizedBox(height: 16),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Perfil', style: textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          'Correo: ${profile?.email ?? ''} · Rol: Administrador',
                          style: textTheme.bodySmall,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: TextField(
                                controller: _nameController,
                                enabled: !busy,
                                decoration: const InputDecoration(
                                  labelText: 'Nombre visible',
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            FilledButton(
                              onPressed: busy ? null : _saveName,
                              child: const Text('Guardar nombre'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Form(
                      key: _pwdFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Text('Cambiar contraseña', style: textTheme.titleMedium),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _currentPwdController,
                            enabled: !busy,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Contraseña actual',
                            ),
                            validator: CampusValidators.validateLoginPassword,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _newPwdController,
                            enabled: !busy,
                            obscureText: true,
                            onChanged: (v) => setState(
                              () => _pwdScore =
                                  CampusValidators.passwordStrengthScore(v),
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Nueva contraseña',
                            ),
                            validator: CampusValidators.validateStrongPassword,
                          ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: _pwdScore / 4,
                            minHeight: 6,
                            backgroundColor: palette.subtleFill,
                            color: _pwdScore >= 3
                                ? palette.successText
                                : palette.warningText,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _confirmPwdController,
                            enabled: !busy,
                            obscureText: true,
                            decoration: const InputDecoration(
                              labelText: 'Confirmar nueva contraseña',
                            ),
                            validator: (v) => v != _newPwdController.text
                                ? 'Las contraseñas no coinciden.'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton(
                              onPressed: busy ? null : _changePassword,
                              child: const Text('Actualizar contraseña'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text('Apariencia', style: textTheme.titleMedium),
                              Text(
                                'Alterna entre modo claro, oscuro o automático.',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        DropdownButton<ThemeMode>(
                          value: widget.preferencesController.themeMode,
                          items: const <DropdownMenuItem<ThemeMode>>[
                            DropdownMenuItem(
                              value: ThemeMode.system,
                              child: Text('Sistema'),
                            ),
                            DropdownMenuItem(
                              value: ThemeMode.light,
                              child: Text('Claro'),
                            ),
                            DropdownMenuItem(
                              value: ThemeMode.dark,
                              child: Text('Oscuro'),
                            ),
                          ],
                          onChanged: (mode) {
                            if (mode != null) {
                              widget.preferencesController.setThemeMode(mode);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
