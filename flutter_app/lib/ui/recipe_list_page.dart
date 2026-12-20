import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/recipe_format.dart';
import '../domain/search.dart';
import 'app_scope.dart';
import 'glass.dart';
import 'recipe_detail_page.dart';
import 'recipe_photo.dart';
import 'theme.dart';

class RecipeListPage extends StatefulWidget {
  const RecipeListPage({super.key, required this.favoritesOnly});

  final bool favoritesOnly;

  @override
  State<RecipeListPage> createState() => _RecipeListPageState();
}

class _RecipeListPageState extends State<RecipeListPage> {
  String _query = '';
  String? _category;
  String? _tag;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final library = controller.library;
    final c = AppColors.of(context);
    final recipes = filterRecipes(
      library.recipes,
      query: _query,
      category: _category,
      tag: _tag,
      favoritesOnly: widget.favoritesOnly,
    );
    final tags = library.allTags;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          Text(widget.favoritesOnly ? 'Favoris' : 'Mes recettes', style: serifStyle(context, 32)),
          const SizedBox(height: 14),
          GlassCard(
            radius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                border: InputBorder.none,
                icon: Icon(Icons.search, color: c.muted),
                hintText: 'Nom, ingrédients ou ID…',
                hintStyle: TextStyle(color: c.muted),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chip(context, 'Toutes', _category == null, () => setState(() => _category = null)),
                for (final cat in library.categories)
                  _chip(context, cat, _category == cat, () => setState(() => _category = _category == cat ? null : cat)),
                if (tags.isNotEmpty)
                  PopupMenuButton<String>(
                    tooltip: 'Filtrer par étiquette',
                    onSelected: (v) => setState(() => _tag = v.isEmpty ? null : v),
                    itemBuilder: (context) => [
                      const PopupMenuItem<String>(value: '', child: Text('Toutes les étiquettes')),
                      for (final t in tags) PopupMenuItem<String>(value: t, child: Text(t)),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Chip(
                        avatar: Icon(Icons.sell_outlined, size: 16, color: c.sageDark),
                        label: Text(_tag ?? 'Étiquettes'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (library.recipes.isEmpty)
            _empty(context, widget.favoritesOnly ? 'Aucun favori' : 'Aucune recette', 'Les recettes que tu ajoutes apparaissent ici.')
          else if (recipes.isEmpty)
            _empty(context, 'Aucune recette ne correspond', 'Modifie la recherche ou les filtres.')
          else
            for (final r in recipes)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _RecipeCard(recipe: r),
              ),
        ],
      ),
    );
  }

  Widget _chip(BuildContext context, String label, bool selected, VoidCallback onTap) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: c.sage,
        labelStyle: TextStyle(color: selected ? c.onSage : c.ink),
        onSelected: (_) => onTap(),
      ),
    );
  }

  Widget _empty(BuildContext context, String title, String subtitle) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Icon(Icons.menu_book_outlined, size: 40, color: c.muted),
          const SizedBox(height: 8),
          Text(title, style: serifStyle(context, 18)),
          const SizedBox(height: 4),
          Text(subtitle, style: TextStyle(color: c.muted)),
        ],
      ),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => RecipeDetailPage(recipeId: recipe.id)),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                RecipePhoto(recipe: recipe, height: 56, width: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        recipe.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.ink),
                      ),
                      const SizedBox(height: 2),
                      Text(recipe.metaLine, style: TextStyle(fontSize: 13, color: c.muted)),
                    ],
                  ),
                ),
                if (recipe.isFavorite) Icon(Icons.star, color: c.clay, semanticLabel: 'Favori'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
