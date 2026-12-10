import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../models/place.dart';
import '../services/places_controller.dart';
import '../widgets/place_widgets.dart';
import 'place_detail_page.dart';

/// Catálogo de instalaciones del campus (pestaña `Explorar -> Instalaciones`).
///
/// Lista los lugares activos de `public.places`, con búsqueda por texto,
/// filtros combinables por zona, planta y categoría, deslizar para actualizar
/// y actualización en tiempo real a través de [PlacesController].
class PlacesCatalogSlot extends StatefulWidget {
  const PlacesCatalogSlot({super.key, required this.controller});

  final PlacesController controller;

  @override
  State<PlacesCatalogSlot> createState() => _PlacesCatalogSlotState();
}

class _PlacesCatalogSlotState extends State<PlacesCatalogSlot> {
  late final TextEditingController _searchController;

  PlacesController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: _controller.filter.query);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    _controller.setQuery('');
  }

  void _resetAll() {
    _searchController.clear();
    _controller.resetFilter();
  }

  Future<void> _pickZone() async {
    final result = await _showOptionsSheet<String>(
      title: 'Zona',
      current: _controller.filter.zone,
      options: PlaceLabels.zones.entries
          .map((e) => _Option<String>(e.key, e.value))
          .toList(),
    );
    if (result != null) _controller.setZone(result.value);
  }

  Future<void> _pickFloor() async {
    final result = await _showOptionsSheet<int>(
      title: 'Planta del edificio',
      current: _controller.filter.floor,
      options: PlaceLabels.floors.entries
          .map((e) => _Option<int>(e.key, e.value))
          .toList(),
    );
    if (result != null) _controller.setFloor(result.value);
  }

  Future<void> _pickCategory() async {
    final result = await _showOptionsSheet<String>(
      title: 'Tipo de lugar',
      current: _controller.filter.category,
      options: _controller.availableCategories
          .map((c) => _Option<String>(c, PlaceLabels.category(c)))
          .toList(),
    );
    if (result != null) _controller.setCategory(result.value);
  }

  /// Devuelve `null` si se cerró sin elegir y `_Selection(null)` para "Todas".
  Future<_Selection<T>?> _showOptionsSheet<T>({
    required String title,
    required T? current,
    required List<_Option<T>> options,
  }) {
    return showModalBottomSheet<_Selection<T>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final palette = sheetContext.palette;
        final textTheme = Theme.of(sheetContext).textTheme;

        Widget tile(String label, T? value) {
          final selected = value == current;
          return ListTile(
            title: Text(label),
            trailing: selected
                ? Icon(Icons.check_rounded, color: palette.textPrimary)
                : null,
            onTap: () => Navigator.of(sheetContext).pop(_Selection<T>(value)),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(title, style: textTheme.titleMedium),
                ),
                tile('Todas', null),
                Divider(height: 1, color: palette.border),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: options
                        .map((o) => tile(o.label, o.value))
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openDetail(Place place) {
    PlaceDetailPage.open(context, controller: _controller, place: place);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final filter = _controller.filter;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: _controller.setQuery,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Buscar laboratorios, aulas, servicios…',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: filter.query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Borrar búsqueda',
                          onPressed: _clearSearch,
                          icon: const Icon(Icons.close_rounded, size: 18),
                        ),
                  isDense: true,
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: <Widget>[
                  _FilterButton(
                    label: filter.zone == null
                        ? 'Zona'
                        : PlaceLabels.zone(filter.zone),
                    active: filter.zone != null,
                    onTap: _pickZone,
                  ),
                  const SizedBox(width: 8),
                  _FilterButton(
                    label: filter.floor == null
                        ? 'Planta'
                        : PlaceLabels.floor(filter.floor),
                    active: filter.floor != null,
                    onTap: _pickFloor,
                  ),
                  const SizedBox(width: 8),
                  _FilterButton(
                    label: filter.category == null
                        ? 'Tipo de lugar'
                        : PlaceLabels.category(filter.category),
                    active: filter.category != null,
                    onTap: _pickCategory,
                  ),
                  if (filter.hasSelections) ...<Widget>[
                    const SizedBox(width: 4),
                    TextButton(
                      onPressed: _controller.clearFilters,
                      child: const Text('Limpiar'),
                    ),
                  ],
                ],
              ),
            ),
            Divider(height: 1, color: palette.border),
            Expanded(child: _buildList(context)),
          ],
        );
      },
    );
  }

  Widget _buildList(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final all = _controller.places;

    if (!_controller.hasLoaded || (_controller.isLoading && all.isEmpty)) {
      return const CatalogLoader();
    }

    if (_controller.errorMessage != null && all.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          child: CatalogMessage(
            icon: Icons.wifi_off_rounded,
            title: 'Sin conexión con la guía',
            message: _controller.errorMessage!,
            actionLabel: 'Reintentar',
            onAction: _controller.refresh,
          ),
        ),
      );
    }

    final visible = _controller.visiblePlaces;

    Widget content;
    if (all.isEmpty) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const <Widget>[
          CatalogMessage(
            icon: Icons.location_city_outlined,
            title: 'Aún no hay instalaciones publicadas',
            message: 'Cuando se agreguen lugares a la guía del campus aparecerán aquí.',
          ),
        ],
      );
    } else if (visible.isEmpty) {
      content = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: <Widget>[
          CatalogMessage(
            icon: Icons.search_off_rounded,
            title: 'Sin resultados',
            message: 'No encontramos lugares con esa búsqueda o filtros. Prueba con otras palabras.',
            actionLabel: 'Ver todos',
            onAction: _resetAll,
          ),
        ],
      );
    } else {
      content = ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: visible.length + 1,
        separatorBuilder: (_, index) => SizedBox(height: index == 0 ? 2 : 10),
        itemBuilder: (context, index) {
          if (index == 0) {
            final count = visible.length;
            return Text(
              count == 1 ? '1 lugar' : '$count lugares',
              style: textTheme.bodySmall,
            );
          }
          final place = visible[index - 1];
          return PlaceCard(
            key: ValueKey<String>('place-${place.id}'),
            place: place,
            controller: _controller,
            onTap: () => _openDetail(place),
          );
        },
      );
    }

    return RefreshIndicator(
      color: palette.textPrimary,
      backgroundColor: palette.elevatedSurface,
      onRefresh: () async {
        await _controller.refresh(silent: true);
        await _controller.loadFavorites();
      },
      child: content,
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = active ? palette.primaryActionFg : palette.textPrimary;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
        decoration: BoxDecoration(
          color: active ? palette.primaryActionBg : palette.subtleFill,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: fg,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, size: 18, color: fg),
          ],
        ),
      ),
    );
  }
}

class _Option<T> {
  const _Option(this.value, this.label);
  final T value;
  final String label;
}

class _Selection<T> {
  const _Selection(this.value);
  final T? value;
}
