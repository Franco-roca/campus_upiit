import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../services/places_controller.dart';
import '../widgets/place_widgets.dart';
import 'place_detail_page.dart';

/// Lista de lugares guardados del visitante (`Tú -> Lugares guardados`).
///
/// Comparte [PlacesController] con el catálogo, así que guardar o quitar un
/// lugar en cualquier pantalla se refleja aquí al instante.
class SavedPlacesPage extends StatefulWidget {
  const SavedPlacesPage({super.key, required this.controller});

  final PlacesController controller;

  @override
  State<SavedPlacesPage> createState() => _SavedPlacesPageState();
}

class _SavedPlacesPageState extends State<SavedPlacesPage> {
  @override
  void initState() {
    super.initState();
    // Reconsulta en segundo plano por si se guardó algo desde otro dispositivo.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.loadFavorites();
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final controller = widget.controller;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lugares guardados'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.border),
        ),
      ),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final saved = controller.favoritePlaces;

          if (controller.isFavoritesLoading && saved.isEmpty) {
            return const CatalogLoader();
          }

          Widget content;
          if (controller.favoritesError != null && saved.isEmpty) {
            content = ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: <Widget>[
                CatalogMessage(
                  icon: Icons.wifi_off_rounded,
                  title: 'No pudimos cargar tus lugares',
                  message: controller.favoritesError!,
                  actionLabel: 'Reintentar',
                  onAction: controller.loadFavorites,
                ),
              ],
            );
          } else if (saved.isEmpty) {
            content = ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const <Widget>[
                CatalogMessage(
                  icon: Icons.bookmark_border_rounded,
                  title: 'Aún no has guardado lugares',
                  message: 'Marca laboratorios, aulas o puntos del recorrido con el ícono de guardar para consultarlos rápidamente desde aquí.',
                ),
              ],
            );
          } else {
            content = ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: saved.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final place = saved[index];
                return PlaceCard(
                  key: ValueKey<String>('saved-${place.id}'),
                  place: place,
                  controller: controller,
                  onTap: () => PlaceDetailPage.open(
                    context,
                    controller: controller,
                    place: place,
                  ),
                );
              },
            );
          }

          return RefreshIndicator(
            color: palette.textPrimary,
            backgroundColor: palette.elevatedSurface,
            onRefresh: controller.loadFavorites,
            child: content,
          );
        },
      ),
    );
  }
}
