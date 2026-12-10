import 'package:flutter/foundation.dart';

import 'place.dart';

/// Criterios combinables del catálogo: texto, zona, planta y categoría.
///
/// Es una clase inmutable y sin dependencias de Flutter/Supabase para poder
/// probarla de forma unitaria.
@immutable
class PlaceFilter {
  const PlaceFilter({this.query = '', this.zone, this.floor, this.category});

  static const PlaceFilter none = PlaceFilter();

  final String query;
  final String? zone;
  final int? floor;
  final String? category;

  bool get hasSelections => zone != null || floor != null || category != null;
  bool get isEmpty => query.trim().isEmpty && !hasSelections;
  int get selectionCount =>
      (zone != null ? 1 : 0) +
      (floor != null ? 1 : 0) +
      (category != null ? 1 : 0);

  PlaceFilter copyWith({
    String? query,
    ValueGetter<String?>? zone,
    ValueGetter<int?>? floor,
    ValueGetter<String?>? category,
  }) {
    return PlaceFilter(
      query: query ?? this.query,
      zone: zone != null ? zone() : this.zone,
      floor: floor != null ? floor() : this.floor,
      category: category != null ? category() : this.category,
    );
  }

  PlaceFilter clearSelections() => PlaceFilter(query: query);

  bool matches(Place place) {
    if (zone != null && place.zone != zone) return false;
    if (floor != null && place.floor != floor) return false;
    if (category != null && place.category != category) return false;

    final needle = normalize(query);
    if (needle.isEmpty) return true;

    return normalize(place.name).contains(needle) ||
        normalize(place.description).contains(needle) ||
        normalize(place.categoryLabel).contains(needle);
  }

  List<Place> apply(Iterable<Place> places) =>
      places.where(matches).toList(growable: false);

  /// Minúsculas y sin acentos para que "quimica" encuentre "Laboratorio de química".
  static String normalize(String input) {
    const from = 'áàäâéèëêíìïîóòöôúùüûñ';
    const to = 'aaaaeeeeiiiioooouuuun';
    final lower = input.toLowerCase().trim();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final char = String.fromCharCode(rune);
      final index = from.indexOf(char);
      buffer.write(index >= 0 ? to[index] : char);
    }
    return buffer.toString();
  }

  @override
  bool operator ==(Object other) =>
      other is PlaceFilter &&
      other.query == query &&
      other.zone == zone &&
      other.floor == floor &&
      other.category == category;

  @override
  int get hashCode => Object.hash(query, zone, floor, category);
}
