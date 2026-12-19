import 'models.dart';
import 'recipe_format.dart';
import 'text_utils.dart';

final RegExp _separators = RegExp(r'[+,;]');

/// Recherche par nom, catégorie, étiquette, ingrédient (plusieurs mots combinés)
/// ou début d'identifiant (4 caractères hexadécimaux minimum).
bool recipeMatches(Recipe r, String query) {
  final q = query.trim();
  if (q.isEmpty) return true;
  final raw = q.contains(_separators) ? q.split(_separators) : q.split(' ');
  final tokens = raw.map(folded).where((t) => t.isNotEmpty).toList();
  if (tokens.isEmpty) return true;
  final haystack = <String>[
    r.title,
    r.category,
    ...r.tags,
    ...r.ingredients.map((i) => i.name),
  ].map(folded).toList();
  return tokens.every((token) {
    if (haystack.any((h) => h.contains(token))) return true;
    final idToken = token.replaceAll('-', '').replaceAll(' ', '');
    return idToken.length >= 4 && r.idString.startsWith(idToken);
  });
}

/// Filtres de la liste (favoris, catégorie, étiquette, recherche), triés par titre.
List<Recipe> filterRecipes(
  List<Recipe> recipes, {
  String query = '',
  String? category,
  String? tag,
  bool favoritesOnly = false,
}) {
  var list = recipes.toList();
  if (favoritesOnly) list = list.where((r) => r.isFavorite).toList();
  if (category != null) list = list.where((r) => r.category == category).toList();
  if (tag != null) list = list.where((r) => r.tags.contains(tag)).toList();
  list = list.where((r) => recipeMatches(r, query)).toList();
  list.sort((a, b) => compareText(a.title, b.title));
  return list;
}
