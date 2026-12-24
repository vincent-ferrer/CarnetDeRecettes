import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import '../domain/quantity.dart';
import '../domain/recipe_format.dart';
import 'app_scope.dart';
import 'cooking_page.dart';
import 'pdf_flow.dart';
import 'glass.dart';
import 'recipe_edit_page.dart';
import 'recipe_photo.dart';
import 'theme.dart';

class RecipeDetailPage extends StatefulWidget {
  const RecipeDetailPage({super.key, required this.recipeId});

  final String recipeId;

  @override
  State<RecipeDetailPage> createState() => _RecipeDetailPageState();
}

class _RecipeDetailPageState extends State<RecipeDetailPage> {
  /// Nombre de portions choisi pour le recalcul (le PDF garde la valeur de la recette).
  int? _servingsOverride;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final recipe = controller.recipeById(widget.recipeId);
    if (recipe == null) {
      return const Scaffold(body: Center(child: Text('Recette introuvable')));
    }
    final c = AppColors.of(context);
    final current = _servingsOverride ?? recipe.servings;
    final factor = recipe.servings > 0 ? current / recipe.servings : 1.0;

    return Scaffold(
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              OutlinedButton.icon(
                key: const ValueKey('export-pdf'),
                onPressed: () => exportRecipesPdf(context, [recipe]),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('PDF'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  key: const ValueKey('start-cooking'),
                  onPressed: recipe.steps.isEmpty
                      ? null
                      : () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              fullscreenDialog: true,
                              builder: (_) => CookingPage(recipeId: recipe.id, initialServings: _servingsOverride),
                            ),
                          );
                        },
                  icon: const Icon(Icons.restaurant),
                  label: const Text('Cuisiner'),
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _topBar(context, recipe),
            if (recipe.photoFile != null) ...[
              const SizedBox(height: 8),
              RecipePhoto(recipe: recipe, height: 220, width: double.infinity, radius: 22),
            ],
            const SizedBox(height: 16),
            Text(recipe.title, style: serifStyle(context, 28)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (recipe.category.isNotEmpty) _pill(context, recipe.category, highlighted: true),
                for (final t in recipe.tags) _pill(context, t),
              ],
            ),
            const SizedBox(height: 14),
            _metaCard(context, recipe),
            const SizedBox(height: 20),
            _ingredients(context, recipe, current, factor),
            if (recipe.steps.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Préparation', style: serifStyle(context, 20)),
              const SizedBox(height: 8),
              for (var i = 0; i < recipe.steps.length; i++) _step(context, i + 1, recipe.steps[i]),
            ],
            if (recipe.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Notes', style: serifStyle(context, 20)),
              const SizedBox(height: 8),
              GlassCard(child: Text(recipe.notes.trim(), style: TextStyle(color: c.ink, height: 1.4))),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${recipe.steps.length} étape${recipe.steps.length > 1 ? 's' : ''}'
                    '${recipe.notes.trim().isEmpty ? '' : ' · 1 note'}',
                    style: TextStyle(color: c.muted, fontSize: 14),
                  ),
                ),
                TextButton.icon(
                  key: const ValueKey('copy-id'),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    await Clipboard.setData(ClipboardData(text: recipe.id));
                    messenger.showSnackBar(const SnackBar(content: Text('Identifiant copié')));
                  },
                  icon: Icon(Icons.copy, size: 14, color: c.muted),
                  label: Text(
                    'ID ${recipe.shortId}',
                    style: TextStyle(color: c.muted, fontSize: 12, fontFamily: 'monospace'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context, Recipe recipe) {
    final controller = AppScope.of(context);
    final c = AppColors.of(context);
    return Row(
      children: [
        IconButton(
          tooltip: 'Retour',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        const Spacer(),
        IconButton(
          key: const ValueKey('favorite-button'),
          tooltip: recipe.isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
          icon: Icon(recipe.isFavorite ? Icons.star : Icons.star_border, color: c.clay),
          onPressed: () => controller.toggleFavorite(recipe.id),
        ),
        PopupMenuButton<String>(
          key: const ValueKey('more-menu'),
          tooltip: 'Plus d’actions',
          onSelected: (value) {
            if (value == 'edit') {
              Navigator.of(context).push(
                MaterialPageRoute<String>(builder: (_) => RecipeEditPage(recipe: recipe)),
              );
            }
            if (value == 'duplicate') _duplicate(recipe);
            if (value == 'delete') _confirmDelete(recipe);
          },
          itemBuilder: (context) => const [
            PopupMenuItem<String>(value: 'edit', child: Text('Modifier')),
            PopupMenuItem<String>(value: 'duplicate', child: Text('Dupliquer')),
            PopupMenuItem<String>(value: 'delete', child: Text('Supprimer')),
          ],
        ),
      ],
    );
  }

  Widget _pill(BuildContext context, String text, {bool highlighted = false}) {
    final c = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: highlighted ? c.sage.withAlpha(51) : c.card,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(text, style: TextStyle(fontSize: 13, color: highlighted ? c.sageDark : c.ink)),
    );
  }

  Widget _metaCard(BuildContext context, Recipe recipe) {
    final c = AppColors.of(context);
    Widget item(String value, String label) => Expanded(
          child: Column(
            children: [
              Text(value, style: serifStyle(context, 16)),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
            ],
          ),
        );
    return GlassCard(
      child: Row(
        children: [
          item('${recipe.servings}', ServingUnit.label(recipe.servingsUnit, recipe.servings)),
          item(durationText(recipe.prepMinutes), 'préparation'),
          item(durationText(recipe.cookMinutes), 'cuisson'),
        ],
      ),
    );
  }

  Widget _ingredients(BuildContext context, Recipe recipe, int current, double factor) {
    final c = AppColors.of(context);
    final unit = ServingUnit.label(recipe.servingsUnit, current);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Ingrédients', style: serifStyle(context, 20)),
        const SizedBox(height: 8),
        GlassCard(
          radius: 24,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                key: const ValueKey('servings-minus'),
                tooltip: 'Une portion de moins',
                icon: const Icon(Icons.remove),
                onPressed: current > 1 ? () => setState(() => _servingsOverride = current - 1) : null,
              ),
              TextButton(
                key: const ValueKey('servings-value'),
                onPressed: () => _askServings(recipe, current),
                child: Text('$current $unit', style: TextStyle(fontWeight: FontWeight.w600, color: c.ink)),
              ),
              IconButton(
                key: const ValueKey('servings-plus'),
                tooltip: 'Une portion de plus',
                icon: const Icon(Icons.add),
                onPressed: current < 999 ? () => setState(() => _servingsOverride = current + 1) : null,
              ),
              if (current != recipe.servings)
                IconButton(
                  key: const ValueKey('servings-reset'),
                  tooltip: 'Revenir aux quantités de la recette',
                  icon: const Icon(Icons.restart_alt),
                  onPressed: () => setState(() => _servingsOverride = null),
                ),
            ],
          ),
        ),
        if (current != recipe.servings)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Quantités recalculées pour $current $unit. Le PDF exporté garde la recette d’origine (${recipe.servingsText}).',
              style: TextStyle(fontSize: 13, color: c.muted),
            ),
          ),
        const SizedBox(height: 4),
        for (final ing in recipe.ingredients)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
            child: Row(
              children: [
                Expanded(child: Text(ing.name, style: TextStyle(color: c.ink))),
                const SizedBox(width: 12),
                Text(ing.display(factor: factor), style: TextStyle(color: c.muted)),
              ],
            ),
          ),
      ],
    );
  }

  Widget _step(BuildContext context, int number, RecipeStep step) {
    final c = AppColors.of(context);
    final minutes = step.timerMinutes;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.sage, shape: BoxShape.circle),
            child: Text('$number', style: TextStyle(color: c.onSage, fontWeight: FontWeight.w700, fontSize: 14)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(step.text, style: TextStyle(color: c.ink, height: 1.4)),
                if (minutes != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.timer_outlined, size: 14, color: c.muted),
                        const SizedBox(width: 4),
                        Text(durationText(minutes), style: TextStyle(fontSize: 13, color: c.muted)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _askServings(Recipe recipe, int current) async {
    final value = await showDialog<int>(
      context: context,
      builder: (_) => _ServingsDialog(
        title: 'Nombre de ${ServingUnit.label(recipe.servingsUnit, 2)}',
        initial: current,
      ),
    );
    if (value != null && value >= 1 && value <= 999 && mounted) {
      setState(() => _servingsOverride = value == recipe.servings ? null : value);
    }
  }

  Future<void> _duplicate(Recipe recipe) async {
    final controller = AppScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await controller.duplicate(recipe.id);
    messenger.showSnackBar(const SnackBar(content: Text('Recette dupliquée')));
  }

  Future<void> _confirmDelete(Recipe recipe) async {
    final controller = AppScope.of(context);
    final navigator = Navigator.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer cette recette ?'),
        content: Text('« ${recipe.title} » sera supprimée définitivement.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok == true) {
      navigator.pop();
      await controller.delete(recipe.id);
    }
  }
}

class _ServingsDialog extends StatefulWidget {
  const _ServingsDialog({required this.title, required this.initial});

  final String title;
  final int initial;

  @override
  State<_ServingsDialog> createState() => _ServingsDialogState();
}

class _ServingsDialogState extends State<_ServingsDialog> {
  late final TextEditingController _text = TextEditingController(text: '${widget.initial}');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _text,
        autofocus: true,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Quantité'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        TextButton(
          onPressed: () => Navigator.of(context).pop(int.tryParse(_text.text.trim())),
          child: const Text('Valider'),
        ),
      ],
    );
  }
}
