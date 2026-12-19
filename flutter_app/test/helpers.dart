import 'package:carnet_de_recettes/domain/models.dart';

final DateTime t0 = DateTime.utc(2026, 12, 1, 10, 0, 0);

Recipe makeRecipe({
  String id = 'a3f9c2e1-0000-4000-8000-000000000001',
  String title = 'Poulet rôti au citron',
  String category = 'Plat',
  List<String> tags = const ['Au four'],
  int servings = 4,
  String servingsUnit = 'personne',
  int prepMinutes = 15,
  int cookMinutes = 60,
  List<Ingredient>? ingredients,
  List<RecipeStep>? steps,
  String notes = '',
  bool isFavorite = false,
  String? photoFile,
  DateTime? modifiedAt,
}) {
  return Recipe(
    id: id,
    title: title,
    category: category,
    tags: tags,
    servings: servings,
    servingsUnit: servingsUnit,
    prepMinutes: prepMinutes,
    cookMinutes: cookMinutes,
    ingredients: ingredients ??
        const [
          Ingredient(id: 'i-1', quantity: '1,6', unit: 'kg', name: 'Poulet fermier'),
          Ingredient(id: 'i-2', quantity: '2', unit: '', name: 'Citrons'),
          Ingredient(id: 'i-3', quantity: '4', unit: 'gousses', name: 'Ail'),
        ],
    steps: steps ??
        const [
          RecipeStep(id: 's-1', text: 'Préchauffer le four.'),
          RecipeStep(id: 's-2', text: 'Faire rôtir.', timerMinutes: 60),
        ],
    notes: notes,
    isFavorite: isFavorite,
    photoFile: photoFile,
    modifiedAt: modifiedAt ?? t0,
  );
}
