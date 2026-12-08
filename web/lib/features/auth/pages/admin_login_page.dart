import 'package:flutter/material.dart';

import '../../../core/config/supabase_initializer.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/status_banner.dart';
import '../services/admin_auth_controller.dart';
import '../services/auth_failure.dart';

/// Pantalla responsiva de inicio de sesión exclusivo para administradores.
class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({
    super.key,
    required this.authController,
    required this.preferencesController,
  });

  final AdminAuthController authController;
  final AppPreferencesController preferencesController;

  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends State<AdminLoginPage> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
      _infoMessage = null;
    });

    if (!(_formKey.currentState?.validate() ?? false)) return;

    try {
      await widget.authController.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
    } on AuthFailure catch (failure) {
      if (!mounted) return;
      setState(() => _errorMessage = failure.message);
    }
  }

  Future<void> _openPasswordResetDialog() async {
    final resetEmailController = TextEditingController(
      text: _emailController.text.trim(),
    );
    final resetFormKey = GlobalKey<FormState>();
    String? dialogError;
    bool sending = false;

    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Recuperar contraseña'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Form(
              key: resetFormKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Text(
                    'Ingresa el correo de tu cuenta administrativa para enviarte un enlace seguro de restablecimiento.',
                  ),
                  const SizedBox(height: 14),
                  if (dialogError != null) ...<Widget>[
                    StatusBanner(
                      message: dialogError!,
                      tone: BannerTone.danger,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: resetEmailController,
                    enabled: !sending,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Correo administrativo',
                      hintText: 'admin@campus.test',
                    ),
                    validator: CampusValidators.validateEmail,
                  ),
                ],
              ),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: sending
                  ? null
                  : () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: sending
                  ? null
                  : () async {
                      if (!(resetFormKey.currentState?.validate() ?? false)) {
                        return;
                      }
                      setDialogState(() {
                        sending = true;
                        dialogError = null;
                      });
                      try {
                        await widget.authController.requestPasswordReset(
                          resetEmailController.text,
                        );
                        if (!dialogContext.mounted) return;
                        Navigator.of(dialogContext).pop(true);
                      } on AuthFailure catch (failure) {
                        setDialogState(() {
                          sending = false;
                          dialogError = failure.message;
                        });
                      }
                    },
              child: sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Enviar enlace'),
            ),
          ],
        ),
      ),
    );

    resetEmailController.dispose();

    if (sent == true && mounted) {
      setState(() {
        _infoMessage =
            'Si la cuenta existe, enviamos instrucciones de recuperación a tu correo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final brightness = Theme.of(context).brightness;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 900;

    final loginCard = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 430),
      child: Container(
        padding: EdgeInsets.all(isWide ? 32 : 24),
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
                  Row(
                    children: <Widget>[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          color: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Image.asset(
                                'assets/images/logo_ipn.jpg',
                                height: 34,
                                fit: BoxFit.contain,
                              ),
                              const SizedBox(width: 8),
                              Image.asset(
                                'assets/images/logo_upiit.jpg',
                                height: 30,
                                fit: BoxFit.contain,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Campus UPIIT',
                              style: textTheme.titleMedium,
                            ),
                            Text(
                              'Panel Web Administrativo',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: brightness == Brightness.dark
                            ? 'Cambiar a modo claro'
                            : 'Cambiar a modo oscuro',
                        onPressed: () =>
                            widget.preferencesController.toggleTheme(brightness),
                        icon: Icon(
                          brightness == Brightness.dark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text('Acceso administrativo', style: textTheme.headlineMedium),
                  const SizedBox(height: 6),
                  Text(
                    'Ingresa con tu cuenta de administrador verificada. El acceso de visitantes está bloqueado.',
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 20),
                  if (!SupabaseInitializer.isReady) ...<Widget>[
                    const StatusBanner(
                      title: 'Modo demostración local',
                      message:
                          'Configura web/.env con SUPABASE_URL y SUPABASE_PUBLISHABLE_KEY para conectar con la base de datos real. Prueba local: admin@campus.test / Admin123!',
                      tone: BannerTone.warning,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_errorMessage != null) ...<Widget>[
                    StatusBanner(
                      message: _errorMessage!,
                      tone: BannerTone.danger,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_infoMessage != null) ...<Widget>[
                    StatusBanner(
                      message: _infoMessage!,
                      tone: BannerTone.success,
                    ),
                    const SizedBox(height: 16),
                  ],
                  TextFormField(
                    controller: _emailController,
                    enabled: !busy,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const <String>[AutofillHints.email],
                    decoration: const InputDecoration(
                      labelText: 'Correo electrónico',
                      hintText: 'admin@campus.test',
                      prefixIcon: Icon(Icons.email_outlined, size: 19),
                    ),
                    validator: CampusValidators.validateEmail,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _passwordController,
                    enabled: !busy,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    autofillHints: const <String>[AutofillHints.password],
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      prefixIcon: const Icon(Icons.lock_outline, size: 19),
                      suffixIcon: IconButton(
                        onPressed: () {
                          setState(
                            () => _obscurePassword = !_obscurePassword,
                          );
                        },
                        tooltip: _obscurePassword
                            ? 'Mostrar contraseña'
                            : 'Ocultar contraseña',
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 19,
                        ),
                      ),
                    ),
                    validator: CampusValidators.validateLoginPassword,
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: busy ? null : _openPasswordResetDialog,
                      child: const Text('¿Olvidaste tu contraseña?'),
                    ),
                  ),
                  const SizedBox(height: 12),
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
                        : const Text('Iniciar sesión'),
                  ),
                  const SizedBox(height: 18),
                  Divider(color: palette.border),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.verified_user_outlined,
                        size: 16,
                        color: palette.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Protegido con RLS en PostgreSQL y validación de rol administrativo.',
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: isWide
                ? ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 40),
                            child: _BrandOverview(palette: palette),
                          ),
                        ),
                        loginCard,
                      ],
                    ),
                  )
                : loginCard,
          ),
        ),
      ),
    );
  }
}

class _BrandOverview extends StatelessWidget {
  const _BrandOverview({required this.palette});

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: palette.subtleFill,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: palette.border),
          ),
          child: Text(
            'IPN · UPIIT Tlaxcala',
            style: textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: palette.brandAccent,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Guía Interactiva del Campus',
          style: textTheme.headlineMedium?.copyWith(fontSize: 30),
        ),
        const SizedBox(height: 12),
        Text(
          'Bienvenido al Panel de Administrador de la Guía Interactiva del Campus UPIIT.',
          style: textTheme.bodyLarge?.copyWith(color: palette.textSecondary),
        ),
      ],
    );
  }
}

