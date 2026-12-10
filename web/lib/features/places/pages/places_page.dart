import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/confirm_password_dialog.dart';
import '../../../core/widgets/status_banner.dart';
import '../../auth/services/admin_auth_controller.dart';
import '../models/campus_place.dart';
import '../services/places_controller.dart';
import '../widgets/place_detail_dialog.dart';
import '../widgets/place_form_dialog.dart';

/// Página de administración completa (CRUD) de lugares del campus (`public.places`).
class PlacesPage extends StatefulWidget {
  const PlacesPage({
    super.key,
    required this.placesController,
    required this.authController,
  });

  final PlacesController placesController;
  final AdminAuthController authController;

  @override
  State<PlacesPage> createState() => _PlacesPageState();
}

class _PlacesPageState extends State<PlacesPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _zoneFilter;
  String? _categoryFilter;
  String _statusFilter = 'all'; // all | active | inactive

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CampusPlace> _filteredPlaces(List<CampusPlace> source) {
    final q = _searchQuery.trim().toLowerCase();
    return source.where((p) {
      if (_statusFilter == 'active' && !p.active) return false;
      if (_statusFilter == 'inactive' && p.active) return false;
      if (_zoneFilter != null && p.zone != _zoneFilter) return false;
      if (_categoryFilter != null && p.category != _categoryFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final match = p.name.toLowerCase().contains(q) ||
            p.description.toLowerCase().contains(q) ||
            p.qrCode.toLowerCase().contains(q);
        if (!match) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _openCreate() async {
    final saved = await showPlaceFormDialog(
      context,
      placesController: widget.placesController,
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lugar registrado correctamente.')),
      );
    }
  }

  Future<void> _openEdit(CampusPlace place) async {
    final saved = await showPlaceFormDialog(
      context,
      placesController: widget.placesController,
      existing: place,
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Cambios guardados en "${place.name}".')),
      );
    }
  }

  Future<void> _toggleActive(CampusPlace place) async {
    final nextActive = !place.active;
    try {
      await widget.placesController.togglePlaceActive(place, nextActive);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextActive
                ? '"${place.name}" activado en el catálogo.'
                : '"${place.name}" desactivado correctamente.',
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

  Future<void> _deletePermanently(CampusPlace place) async {
    final confirmedPassword = await showConfirmPasswordDialog(
      context,
      authController: widget.authController,
      title: 'Eliminar lugar permanentemente',
      description:
          'Estás por eliminar "${place.name}". Se recomienda desactivar el lugar en su lugar para conservar el historial. Si deseas eliminarlo de forma irreversible, confirma con tu contraseña.',
      confirmLabel: 'Eliminar lugar',
      destructive: true,
    );
    if (confirmedPassword == null) return;

    try {
      await widget.placesController.deletePlacePermanently(place);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${place.name}" eliminado de la base de datos.')),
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

    return ListenableBuilder(
      listenable: widget.placesController,
      builder: (context, _) {
        final controller = widget.placesController;
        final filtered = _filteredPlaces(controller.places);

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
                        Text('Lugares del campus', style: textTheme.titleLarge),
                        Text(
                          '${controller.places.length} lugares registrados · ${controller.places.where((p) => p.active).length} activos',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: <Widget>[
                        OutlinedButton.icon(
                          onPressed: controller.isLoading
                              ? null
                              : () => controller.refresh(),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Actualizar'),
                        ),
                        FilledButton.icon(
                          onPressed: controller.isSaving ? null : _openCreate,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Nuevo lugar'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (controller.errorMessage != null) ...<Widget>[
                  StatusBanner(
                    message: controller.errorMessage!,
                    tone: BannerTone.danger,
                  ),
                  const SizedBox(height: 14),
                ],
                _FiltersBar(
                  palette: palette,
                  searchController: _searchController,
                  zoneFilter: _zoneFilter,
                  categoryFilter: _categoryFilter,
                  statusFilter: _statusFilter,
                  onSearchChanged: (v) => setState(() => _searchQuery = v),
                  onZoneChanged: (v) => setState(() => _zoneFilter = v),
                  onCategoryChanged: (v) => setState(() => _categoryFilter = v),
                  onStatusChanged: (v) => setState(() => _statusFilter = v),
                ),
                const SizedBox(height: 16),
                if (controller.isLoading && controller.places.isEmpty)
                  const Expanded(
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (filtered.isEmpty)
                  Expanded(
                    child: Center(
                      child: Text(
                        'No se encontraron lugares con los filtros actuales.',
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: isDesktop
                        ? _PlacesDesktopTable(
                            places: filtered,
                            onView: (p) => showPlaceDetailDialog(
                              context,
                              place: p,
                              onEdit: () => _openEdit(p),
                            ),
                            onEdit: _openEdit,
                            onToggleActive: _toggleActive,
                            onDelete: _deletePermanently,
                          )
                        : ListView.separated(
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) => _PlaceMobileCard(
                              place: filtered[index],
                              onView: () => showPlaceDetailDialog(
                                context,
                                place: filtered[index],
                                onEdit: () => _openEdit(filtered[index]),
                              ),
                              onEdit: () => _openEdit(filtered[index]),
                              onToggleActive: () =>
                                  _toggleActive(filtered[index]),
                              onDelete: () =>
                                  _deletePermanently(filtered[index]),
                            ),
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

class _FiltersBar extends StatelessWidget {
  const _FiltersBar({
    required this.palette,
    required this.searchController,
    required this.zoneFilter,
    required this.categoryFilter,
    required this.statusFilter,
    required this.onSearchChanged,
    required this.onZoneChanged,
    required this.onCategoryChanged,
    required this.onStatusChanged,
  });

  final AppPalette palette;
  final TextEditingController searchController;
  final String? zoneFilter;
  final String? categoryFilter;
  final String statusFilter;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String?> onZoneChanged;
  final ValueChanged<String?> onCategoryChanged;
  final ValueChanged<String> onStatusChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          SizedBox(
            width: 260,
            child: TextField(
              controller: searchController,
              onChanged: onSearchChanged,
              decoration: const InputDecoration(
                labelText: 'Buscar por nombre, descripción o QR',
                prefixIcon: Icon(Icons.search, size: 19),
              ),
            ),
          ),
          SizedBox(
            width: 190,
            child: DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: zoneFilter,
              decoration: const InputDecoration(labelText: 'Zona'),
              items: <DropdownMenuItem<String?>>[
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Todas las zonas'),
                ),
                ...CampusPlace.allowedZones.map(
                  (z) => DropdownMenuItem<String?>(
                    value: z,
                    child: Text(CampusPlace.zoneLabel(z)),
                  ),
                ),
              ],
              onChanged: onZoneChanged,
            ),
          ),
          SizedBox(
            width: 185,
            child: DropdownButtonFormField<String?>(
              isExpanded: true,
              initialValue: categoryFilter,
              decoration: const InputDecoration(labelText: 'Categoría'),
              items: <DropdownMenuItem<String?>>[
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Todas'),
                ),
                ...CampusPlace.allowedCategories.map(
                  (c) => DropdownMenuItem<String?>(
                    value: c,
                    child: Text(CampusPlace.categoryLabel(c)),
                  ),
                ),
              ],
              onChanged: onCategoryChanged,
            ),
          ),
          SizedBox(
            width: 160,
            child: DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: statusFilter,
              decoration: const InputDecoration(labelText: 'Estado'),
              items: const <DropdownMenuItem<String>>[
                DropdownMenuItem<String>(value: 'all', child: Text('Todos')),
                DropdownMenuItem<String>(
                  value: 'active',
                  child: Text('Solo activos'),
                ),
                DropdownMenuItem<String>(
                  value: 'inactive',
                  child: Text('Solo inactivos'),
                ),
              ],
              onChanged: (v) {
                if (v != null) onStatusChanged(v);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _PlacesDesktopTable extends StatelessWidget {
  const _PlacesDesktopTable({
    required this.places,
    required this.onView,
    required this.onEdit,
    required this.onToggleActive,
    required this.onDelete,
  });

  final List<CampusPlace> places;
  final ValueChanged<CampusPlace> onView;
  final ValueChanged<CampusPlace> onEdit;
  final ValueChanged<CampusPlace> onToggleActive;
  final ValueChanged<CampusPlace> onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      decoration: BoxDecoration(
        color: palette.elevatedSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border),
      ),
      child: SingleChildScrollView(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStatePropertyAll<Color>(palette.surface),
            columns: const <DataColumn>[
              DataColumn(label: Text('Lugar')),
              DataColumn(label: Text('Categoría')),
              DataColumn(label: Text('Ubicación')),
              DataColumn(label: Text('QR')),
              DataColumn(label: Text('Multimedia')),
              DataColumn(label: Text('Estado')),
              DataColumn(label: Text('Acciones')),
            ],
            rows: places.map((place) {
              return DataRow(
                cells: <DataCell>[
                  DataCell(
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 230),
                      child: InkWell(
                        onTap: () => onView(place),
                        child: Text(
                          place.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                  DataCell(Text(CampusPlace.categoryLabel(place.category))),
                  DataCell(Text(place.formattedLocation)),
                  DataCell(
                    Text(
                      place.qrCode,
                      style: const TextStyle(fontFamily: 'monospace'),
                    ),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.image_outlined,
                          size: 17,
                          color: place.hasImage
                              ? palette.successText
                              : palette.textMuted,
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.view_in_ar_outlined,
                          size: 17,
                          color: place.hasModel
                              ? palette.successText
                              : palette.textMuted,
                        ),
                      ],
                    ),
                  ),
                  DataCell(
                    _StatusChip(active: place.active),
                  ),
                  DataCell(
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        IconButton(
                          tooltip: 'Ver detalle y QR',
                          onPressed: () => onView(place),
                          icon: const Icon(Icons.qr_code_2, size: 18),
                        ),
                        TextButton.icon(
                          onPressed: () => onEdit(place),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Editar'),
                        ),
                        IconButton(
                          tooltip: place.active
                              ? 'Desactivar lugar'
                              : 'Activar lugar',
                          onPressed: () => onToggleActive(place),
                          icon: Icon(
                            place.active
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 18,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => onDelete(place),
                          style: TextButton.styleFrom(
                            foregroundColor: palette.dangerText,
                          ),
                          icon: const Icon(Icons.delete_outline, size: 16),
                          label: const Text('Eliminar'),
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
    );
  }
}

class _PlaceMobileCard extends StatelessWidget {
  const _PlaceMobileCard({
    required this.place,
    required this.onView,
    required this.onEdit,
    required this.onToggleActive,
    required this.onDelete,
  });

  final CampusPlace place;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(place.name, style: textTheme.titleMedium),
                ),
                _StatusChip(active: place.active),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${CampusPlace.categoryLabel(place.category)} · ${place.formattedLocation}',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            Text(
              place.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  onPressed: onView,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
                  icon: const Icon(Icons.qr_code_2, size: 16),
                  label: const Text('Detalle'),
                ),
                OutlinedButton.icon(
                  onPressed: onEdit,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Editar'),
                ),
                OutlinedButton.icon(
                  onPressed: onToggleActive,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
                  icon: Icon(
                    place.active
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 16,
                  ),
                  label: Text(place.active ? 'Desactivar' : 'Activar'),
                ),
                IconButton(
                  tooltip: 'Eliminar permanentemente',
                  onPressed: onDelete,
                  icon: Icon(Icons.delete_outline, color: palette.dangerText),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.active});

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
