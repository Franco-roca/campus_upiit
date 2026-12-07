import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../services/auth_controller.dart';
import '../services/auth_failure.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({
    super.key,
    required this.authController,
    this.initialEmail = '',
  });

  final AuthController authController;
  final String initialEmail;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;

  bool _emailSent = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) return;

    try {
      await widget.authController.requestPasswordReset(_emailController.text);
      if (!mounted) return;
      setState(() => _emailSent = true);
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      setState(() => _errorMessage = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recuperar acceso'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.border),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: _emailSent
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: palette.subtleFill,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: palette.border),
                            ),
                            child: Icon(
                              Icons.mail_outline_rounded,
                              color: palette.textPrimary,
                              size: 22,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Enlace enviado',
                          style: textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Si existe una cuenta asociada a ${_emailController.text.trim()}, recibirás un mensaje con las instrucciones para restablecer tu contraseña.',
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 28),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Listo'),
                        ),
                      ],
                    )
                  : ListenableBuilder(
                      listenable: widget.authController,
                      builder: (context, _) {
                        final busy = widget.authController.isBusy;

                        return Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(
                                'Restablecer contraseña',
                                style: textTheme.titleLarge,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Ingresa el correo electrónico con el que te registraste y te enviaremos un enlace para elegir una nueva contraseña.',
                                style: textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 24),
                              if (_errorMessage != null) ...<Widget>[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.dangerSurface,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: palette.dangerText.withValues(
                                        alpha: 0.35,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    _errorMessage!,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: palette.dangerText,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 18),
                              ],
                              TextFormField(
                                controller: _emailController,
                                enabled: !busy,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.done,
                                autocorrect: false,
                                onFieldSubmitted: (_) => _submit(),
                                decoration: const InputDecoration(
                                  labelText: 'Correo electrónico',
                                  hintText: 'correo@ejemplo.com',
                                ),
                                validator: (value) {
                                  final text = (value ?? '').trim();
                                  if (text.isEmpty) {
                                    return 'Ingresa tu correo electrónico.';
                                  }
                                  if (!text.contains('@') ||
                                      !text.contains('.')) {
                                    return 'Ingresa un correo electrónico válido.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 22),
                              FilledButton(
                                onPressed: busy ? null : _submit,
                                child: busy
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: palette.primaryActionFg,
                                        ),
                                      )
                                    : const Text('Enviar enlace'),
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
    );
  }
}
