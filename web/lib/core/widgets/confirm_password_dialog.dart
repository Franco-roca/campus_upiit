import 'package:flutter/material.dart';

import '../../features/auth/services/admin_auth_controller.dart';
import '../../features/auth/services/auth_failure.dart';
import '../theme/app_theme.dart';
import '../utils/validators.dart';
import 'status_banner.dart';

/// Solicita la contraseña actual del administrador antes de ejecutar una acción
/// crítica (eliminación permanente, cambio de rol/estado o desactivación de 2FA).
Future<String?> showConfirmPasswordDialog(
  BuildContext context, {
  required AdminAuthController authController,
  required String title,
  required String description,
  String confirmLabel = 'Confirmar con contraseña',
  bool destructive = false,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _ConfirmPasswordDialog(
      authController: authController,
      title: title,
      description: description,
      confirmLabel: confirmLabel,
      destructive: destructive,
    ),
  );
}

class _ConfirmPasswordDialog extends StatefulWidget {
  const _ConfirmPasswordDialog({
    required this.authController,
    required this.title,
    required this.description,
    required this.confirmLabel,
    required this.destructive,
  });

  final AdminAuthController authController;
  final String title;
  final String description;
  final String confirmLabel;
  final bool destructive;

  @override
  State<_ConfirmPasswordDialog> createState() => _ConfirmPasswordDialogState();
}

class _ConfirmPasswordDialogState extends State<_ConfirmPasswordDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscure = true;
  bool _verifying = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _verifying = true);
    try {
      final password = _passwordController.text;
      await widget.authController.verifyCurrentPassword(password);
      if (!mounted) return;
      Navigator.of(context).pop(password);
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = failure.message;
        _verifying = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'No fue posible validar tu contraseña. Intenta de nuevo.';
        _verifying = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return AlertDialog(
      title: Row(
        children: <Widget>[
          Icon(
            Icons.verified_user_outlined,
            size: 21,
            color: widget.destructive ? palette.dangerText : palette.brandAccent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(widget.title, style: textTheme.titleMedium),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(widget.description, style: textTheme.bodyMedium),
              const SizedBox(height: 14),
              if (_error != null) ...<Widget>[
                StatusBanner(
                  message: _error!,
                  tone: BannerTone.danger,
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _passwordController,
                enabled: !_verifying,
                obscureText: _obscure,
                autofocus: true,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Contraseña actual',
                  prefixIcon: const Icon(Icons.lock_outline, size: 19),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 19,
                    ),
                  ),
                ),
                validator: CampusValidators.validateLoginPassword,
              ),
            ],
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: _verifying ? null : () => Navigator.of(context).pop(null),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _verifying ? null : _submit,
          style: widget.destructive
              ? FilledButton.styleFrom(
                  backgroundColor: palette.dangerText,
                  foregroundColor: Colors.white,
                )
              : null,
          child: _verifying
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
