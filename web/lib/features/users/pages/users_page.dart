import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/widgets/confirm_password_dialog.dart';
import '../../../core/widgets/status_banner.dart';
import '../../auth/services/admin_auth_controller.dart';
import '../models/managed_user.dart';
import '../services/users_controller.dart';

/// Página de gestión de usuarios (`public.profiles`) con confirmación de
/// contraseña para cambios sensibles de rol o estado activo.
class UsersPage extends StatefulWidget {
  const UsersPage({
    super.key,
    required this.usersController,
    required this.authController,
  });

  final UsersController usersController;
  final AdminAuthController authController;

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  String _search = '';
  String _roleFilter = 'all';

  List<ManagedUser> _filtered(List<ManagedUser> users) {
    final q = _search.trim().toLowerCase();
    return users.where((u) {
      if (_roleFilter != 'all' && u.role != _roleFilter) return false;
      if (q.isNotEmpty) {
        final match = u.name.toLowerCase().contains(q) ||
            u.email.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _changeRole(ManagedUser user, String nextRole) async {
    final password = await showConfirmPasswordDialog(
      context,
      authController: widget.authController,
      title: 'Cambiar rol de usuario',
      description:
          'Vas a cambiar el rol de "${user.name}" a "${nextRole == 'admin' ? 'Administrador' : 'Visitante'}". Ingresa tu contraseña para autorizar el cambio.',
      confirmLabel: 'Confirmar cambio',
    );
    if (password == null) return;

    try {
      await widget.usersController.updateUser(
        target: user,
        currentAdminId: widget.authController.profile?.id ?? '',
        nextRole: nextRole,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rol actualizado para ${user.name}.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Bad state: ', '')),
        ),
      );
    }
  }

  Future<void> _toggleActive(ManagedUser user) async {
    final nextActive = !user.active;
    final password = await showConfirmPasswordDialog(
      context,
      authController: widget.authController,
      title: nextActive ? 'Reactivar usuario' : 'Desactivar usuario',
      description: nextActive
          ? 'Vas a reactivar la cuenta de "${user.name}". Ingresa tu contraseña para continuar.'
          : 'Vas a desactivar la cuenta de "${user.name}". No podrá consultar lugares, favoritos ni eventos hasta ser reactivado.',
      confirmLabel: nextActive ? 'Reactivar' : 'Desactivar',
      destructive: !nextActive,
    );
    if (password == null) return;

    try {
      await widget.usersController.updateUser(
        target: user,
        currentAdminId: widget.authController.profile?.id ?? '',
        nextActive: nextActive,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextActive
                ? 'Cuenta de ${user.name} reactivada.'
                : 'Cuenta de ${user.name} desactivada.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString().replaceFirst('Bad state: ', '')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final currentAdminId = widget.authController.profile?.id ?? '';

    return ListenableBuilder(
      listenable: widget.usersController,
      builder: (context, _) {
        final controller = widget.usersController;
        final filtered = _filtered(controller.users);

        return LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 900;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Gestión de usuarios', style: textTheme.titleLarge),
                        Text(
                          '${controller.users.length} cuentas registradas en el sistema',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                    OutlinedButton.icon(
                      onPressed: controller.isLoading
                          ? null
                          : () => controller.refresh(),
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Actualizar'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (controller.isRpcMissing) ...<Widget>[
                  const StatusBanner(
                    title: 'Migración SQL pendiente para edición administrativa',
                    message:
                        'Actualmente se muestran los perfiles en modo solo lectura. Ejecuta supabase/migrations/008_user_administration.sql en el SQL Editor de Supabase para habilitar los correos y la edición segura de roles/estados vía RPC.',
                    tone: BannerTone.warning,
                  ),
                  const SizedBox(height: 14),
                ],
                if (controller.errorMessage != null) ...<Widget>[
                  StatusBanner(
                    message: controller.errorMessage!,
                    tone: BannerTone.danger,
                  ),
                  const SizedBox(height: 14),
                ],
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.border),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: <Widget>[
                      SizedBox(
                        width: 280,
                        child: TextField(
                          onChanged: (v) => setState(() => _search = v),
                          decoration: const InputDecoration(
                            labelText: 'Buscar por nombre o correo',
                            prefixIcon: Icon(Icons.search, size: 19),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 200,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue: _roleFilter,
                          decoration: const InputDecoration(labelText: 'Rol'),
                          items: const <DropdownMenuItem<String>>[
                            DropdownMenuItem(value: 'all', child: Text('Todos')),
                            DropdownMenuItem(
                              value: 'admin',
                              child: Text('Administradores'),
                            ),
                            DropdownMenuItem(
                              value: 'visitor',
                              child: Text('Visitantes'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _roleFilter = v);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (controller.isLoading && controller.users.isEmpty)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (filtered.isEmpty)
                  Expanded(
                    child: Center(
                      child: Text(
                        'No se encontraron usuarios.',
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: isDesktop
                        ? Container(
                            decoration: BoxDecoration(
                              color: palette.elevatedSurface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: palette.border),
                            ),
                            child: SingleChildScrollView(
                              child: SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: DataTable(
                                  headingRowColor: WidgetStatePropertyAll<Color>(
                                    palette.surface,
                                  ),
                                  columns: const <DataColumn>[
                                    DataColumn(label: Text('Nombre')),
                                    DataColumn(label: Text('Correo')),
                                    DataColumn(label: Text('Rol')),
                                    DataColumn(label: Text('Estado')),
                                    DataColumn(label: Text('Registro')),
                                    DataColumn(label: Text('Acciones')),
                                  ],
                                  rows: filtered.map((user) {
                                    final isSelf = user.id == currentAdminId;
                                    return DataRow(
                                      cells: <DataCell>[
                                        DataCell(
                                          Text(
                                            isSelf
                                                ? '${user.name} (Tú)'
                                                : user.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            user.email.isEmpty
                                                ? '—'
                                                : user.email,
                                          ),
                                        ),
                                        DataCell(_RoleChip(role: user.role)),
                                        DataCell(
                                          _UserStatusChip(active: user.active),
                                        ),
                                        DataCell(
                                          Text(
                                            CampusDateFormatter.formatShortDate(
                                              user.createdAt,
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          isSelf
                                              ? Text(
                                                  'Sesión actual',
                                                  style: textTheme.bodySmall,
                                                )
                                              : Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: <Widget>[
                                                    OutlinedButton(
                                                      onPressed: controller
                                                              .isSaving
                                                          ? null
                                                          : () => _changeRole(
                                                                user,
                                                                user.isAdmin
                                                                    ? 'visitor'
                                                                    : 'admin',
                                                              ),
                                                      style: OutlinedButton
                                                          .styleFrom(
                                                        minimumSize:
                                                            const Size(0, 34),
                                                      ),
                                                      child: Text(
                                                        user.isAdmin
                                                            ? 'Pasar a visitante'
                                                            : 'Hacer admin',
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    OutlinedButton(
                                                      onPressed:
                                                          controller.isSaving
                                                              ? null
                                                              : () =>
                                                                  _toggleActive(
                                                                    user,
                                                                  ),
                                                      style: OutlinedButton
                                                          .styleFrom(
                                                        minimumSize:
                                                            const Size(0, 34),
                                                      ),
                                                      child: Text(
                                                        user.active
                                                            ? 'Desactivar'
                                                            : 'Reactivar',
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),
                                      ],
                                    );
                                  }).toList(),
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final user = filtered[index];
                              final isSelf = user.id == currentAdminId;
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          Expanded(
                                            child: Text(
                                              isSelf
                                                  ? '${user.name} (Tú)'
                                                  : user.name,
                                              style: textTheme.titleMedium,
                                            ),
                                          ),
                                          _RoleChip(role: user.role),
                                          const SizedBox(width: 6),
                                          _UserStatusChip(active: user.active),
                                        ],
                                      ),
                                      if (user.email.isNotEmpty) ...<Widget>[
                                        const SizedBox(height: 4),
                                        Text(
                                          user.email,
                                          style: textTheme.bodySmall,
                                        ),
                                      ],
                                      if (!isSelf) ...<Widget>[
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: <Widget>[
                                            OutlinedButton(
                                              onPressed: controller.isSaving
                                                  ? null
                                                  : () => _changeRole(
                                                        user,
                                                        user.isAdmin
                                                            ? 'visitor'
                                                            : 'admin',
                                                      ),
                                              style: OutlinedButton.styleFrom(
                                                minimumSize: const Size(0, 36),
                                              ),
                                              child: Text(
                                                user.isAdmin
                                                    ? 'Pasar a visitante'
                                                    : 'Hacer admin',
                                              ),
                                            ),
                                            OutlinedButton(
                                              onPressed: controller.isSaving
                                                  ? null
                                                  : () => _toggleActive(user),
                                              style: OutlinedButton.styleFrom(
                                                minimumSize: const Size(0, 36),
                                              ),
                                              child: Text(
                                                user.active
                                                    ? 'Desactivar'
                                                    : 'Reactivar',
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _RoleChip extends StatelessWidget {
  const _RoleChip({required this.role});

  final String role;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isAdmin = role == 'admin';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isAdmin
            ? palette.brandAccent.withValues(alpha: 0.14)
            : palette.subtleFill,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        isAdmin ? 'Admin' : 'Visitante',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isAdmin ? palette.brandAccent : palette.textSecondary,
        ),
      ),
    );
  }
}

class _UserStatusChip extends StatelessWidget {
  const _UserStatusChip({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: active ? palette.successSurface : palette.dangerSurface,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        active ? 'Activo' : 'Inactivo',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: active ? palette.successText : palette.dangerText,
        ),
      ),
    );
  }
}
