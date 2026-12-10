import 'package:flutter/material.dart';

import '../../../core/notifications/local_notification_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/utils/date_formatter.dart';
import '../../auth/pages/reset_password_page.dart';
import '../../auth/services/auth_controller.dart';
import '../../auth/services/auth_failure.dart';
import '../../catalog/pages/saved_places_page.dart';
import '../../catalog/services/places_controller.dart';
import '../../visits/pages/visit_history_page.dart';
import '../../visits/services/visits_controller.dart';

/// Pestaña "Tú": perfil del visitante, accesos personales y preferencias de la app.
class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.authController,
    required this.preferencesController,
    required this.placesController,
    this.visitsController,
  });

  final AuthController authController;
  final AppPreferencesController preferencesController;
  final PlacesController placesController;

  /// `null` en modo conectado mientras no exista `SupabaseVisitRepository`.
  final VisitsController? visitsController;

  String _themeLabel(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => 'Usar tema del dispositivo',
      ThemeMode.light => 'Claro',
      ThemeMode.dark => 'Oscuro',
    };
  }

  Future<void> _showEditNameSheet(BuildContext context, String currentName) async {
    final textController = TextEditingController(text: currentName);
    final formKey = GlobalKey<FormState>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        String? localError;

        return StatefulBuilder(
          builder: (sheetContext, setModalState) {
            final bottomInset = MediaQuery.of(sheetContext).viewInsets.bottom;

            Future<void> save() async {
              if (!(formKey.currentState?.validate() ?? false)) return;
              setModalState(() => localError = null);

              try {
                await authController.updateDisplayName(textController.text);
                if (!sheetContext.mounted) return;
                Navigator.of(sheetContext).pop();
              } on AuthFailure catch (failure) {
                setModalState(() => localError = failure.message);
              }
            }

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: palette.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Editar nombre',
                      style: Theme.of(sheetContext).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 14),
                    if (localError != null) ...<Widget>[
                      Text(
                        localError!,
                        style: TextStyle(
                          color: palette.dangerText,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextFormField(
                      controller: textController,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => save(),
                      decoration: const InputDecoration(
                        labelText: 'Nombre',
                      ),
                      validator: (value) {
                        if ((value ?? '').trim().isEmpty) {
                          return 'El nombre no puede quedar vacío.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            child: const Text('Cancelar'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ListenableBuilder(
                            listenable: authController,
                            builder: (context, _) {
                              final busy = authController.isBusy;
                              return FilledButton(
                                onPressed: busy ? null : save,
                                child: busy
                                    ? SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: palette.primaryActionFg,
                                        ),
                                      )
                                    : const Text('Guardar'),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showThemeSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        final current = preferencesController.themeMode;

        Widget option(ThemeMode mode, String title, IconData icon) {
          final selected = current == mode;
          return ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: Icon(icon, size: 21, color: palette.textPrimary),
            title: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: palette.textPrimary,
              ),
            ),
            trailing: selected
                ? Icon(Icons.check_rounded, size: 20, color: palette.textPrimary)
                : null,
            onTap: () {
              preferencesController.setThemeMode(mode);
              Navigator.of(sheetContext).pop();
            },
          );
        }

        return Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  'Apariencia',
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
              option(
                ThemeMode.system,
                'Usar tema del dispositivo',
                Icons.brightness_auto_outlined,
              ),
              option(
                ThemeMode.light,
                'Modo claro',
                Icons.light_mode_outlined,
              ),
              option(
                ThemeMode.dark,
                'Modo oscuro',
                Icons.dark_mode_outlined,
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Cerrar sesión'),
          content: const Text(
            '¿Deseas salir de tu cuenta en este dispositivo?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Salir'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await authController.signOut();
    } on AuthFailure catch (failure) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        authController,
        preferencesController,
      ]),
      builder: (context, _) {
        final profile = authController.profile;
        if (profile == null) {
          return const SizedBox.shrink();
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: palette.subtleFill,
                    shape: BoxShape.circle,
                    border: Border.all(color: palette.border),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    profile.initials,
                    style: textTheme.titleLarge?.copyWith(fontSize: 20),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        profile.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profile.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Desde ${CampusDateFormatter.formatFullDate(profile.createdAt)}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _showEditNameSheet(context, profile.name),
                  tooltip: 'Editar nombre',
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _SectionGroup(
              title: 'Tu recorrido',
              children: <Widget>[
                _SettingTile(
                  icon: Icons.bookmark_border_rounded,
                  title: 'Lugares guardados',
                  subtitle: 'Instalaciones marcadas para consulta rápida',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SavedPlacesPage(controller: placesController),
                      ),
                    );
                  },
                ),
                Divider(height: 1, indent: 50, color: palette.border),
                _SettingTile(
                  icon: Icons.history_rounded,
                  title: 'Historial de visitas',
                  subtitle: 'Puntos recorridos en el campus',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => VisitHistoryPage(
                          visitsController: visitsController,
                          placesController: placesController,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            _SectionGroup(
              title: 'Preferencias',
              children: <Widget>[
                _SettingTile(
                  icon: Icons.contrast_rounded,
                  title: 'Apariencia',
                  subtitle: _themeLabel(preferencesController.themeMode),
                  onTap: () => _showThemeSheet(context),
                ),
                Divider(height: 1, indent: 50, color: palette.border),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.notifications_none_rounded,
                        size: 22,
                        color: palette.textPrimary,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Avisos de actividades',
                              style: textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Notificar cuando se publiquen eventos próximos',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: preferencesController.notificationsEnabled,
                        onChanged: (enabled) async {
                          await preferencesController.setNotificationsEnabled(
                            enabled,
                          );
                          if (enabled) {
                            await LocalNotificationService.instance
                                .requestPermissionsIfNeeded();
                          }
                        },
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, indent: 50, color: palette.border),
                _SettingTile(
                  icon: Icons.lock_outline_rounded,
                  title: 'Cambiar contraseña',
                  subtitle: 'Actualizar clave de acceso',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ResetPasswordPage(
                          authController: authController,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            _SectionGroup(
              children: <Widget>[
                _SettingTile(
                  icon: Icons.logout_rounded,
                  title: 'Cerrar sesión',
                  showChevron: false,
                  onTap: () => _confirmSignOut(context),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _SectionGroup extends StatelessWidget {
  const _SectionGroup({
    required this.children,
    this.title,
  });

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (title != null) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title!,
              style: textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
        Container(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: palette.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.showChevron = true,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 22, color: palette.textPrimary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: textTheme.titleSmall),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(subtitle!, style: textTheme.bodySmall),
                  ],
                ],
              ),
            ),
            if (showChevron)
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: palette.textMuted,
              ),
          ],
        ),
      ),
    );
  }
}
