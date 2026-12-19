import 'package:carnet_de_recettes/domain/models.dart';
import 'package:carnet_de_recettes/domain/search.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  final poulet = makeRecipe();
  final veloute = makeRecipe(
    id: 'b0000000-0000-4000-8000-000000000002',
    title: 'Velouté de potimarron',
    category: 'Entrée',
    tags: const [],
    isFavorite: true,
    ingredients: const [
      Ingredient(id: 'v-1', quantity: '1', unit: 'kg', name: 'Potimarron'),
      Ingredient(id: 'v-2', quantity: '20', unit: 'cl', name: 'Crème'),
    ],
  );
  final tarte = makeRecipe(
    id: 'c0000000-0000-4000-8000-000000000003',
    title: 'Tarte aux pommes',
    category: 'Dessert',
    tags: const ['Goûter'],
    ingredients: const [
      Ingredient(id: 't-1', quantity: '6', unit: '', name: 'Pommes'),
      Ingredient(id: 't-2', quantity: '250', unit: 'g', name: 'Farine'),
    ],
  );
  final all = [tarte, veloute, poulet];

  group('recipeMatches', () {
    test('requête vide', () {
      expect(recipeMatches(poulet, ''), isTrue);
      expect(recipeMatches(poulet, '   '), isTrue);
    });
    test('titre, sans accents ni casse', () {
      expect(recipeMatches(poulet, 'POULET'), isTrue);
      expect(recipeMatches(poulet, 'roti'), isTrue);
      expect(recipeMatches(poulet, 'tarte'), isFalse);
    });
    test('ingrédients combinés', () {
      expect(recipeMatches(poulet, 'poulet citron'), isTrue);
      expect(recipeMatches(poulet, 'poulet + ail'), isTrue);
      expect(recipeMatches(poulet, 'poulet, farine'), isFalse);
      expect(recipeMatches(tarte, 'pommes + farine'), isTrue);
    });
    test('étiquettes et catégories', () {
      expect(recipeMatches(poulet, 'au four'), isTrue);
      expect(recipeMatches(veloute, 'entree'), isTrue);
    });
    test('identifiant : 4 caractères minimum', () {
      expect(recipeMatches(poulet, 'a3f9'), isTrue);
      expect(recipeMatches(poulet, 'a3f9c2e1'), isTrue);
      expect(recipeMatches(poulet, 'A3F9C2E1-0000'), isTrue);
      expect(recipeMatches(poulet, 'a3f'), isFalse);
      expect(recipeMatches(veloute, 'a3f9'), isFalse);
    });
  });

  group('filterRecipes', () {
    test('tri par titre', () {
      final titles = filterRecipes(all).map((r) => r.title).toList();
      expect(titles, ['Poulet rôti au citron', 'Tarte aux pommes', 'Velouté de potimarron']);
    });
    test('favoris, catégorie, étiquette', () {
      expect(filterRecipes(all, favoritesOnly: true).map((r) => r.title), ['Velouté de potimarron']);
      expect(filterRecipes(all, category: 'Dessert').map((r) => r.title), ['Tarte aux pommes']);
      expect(filterRecipes(all, tag: 'Goûter').map((r) => r.title), ['Tarte aux pommes']);
    });
    test('filtres combinés avec une recherche', () {
      expect(filterRecipes(all, category: 'Plat', query: 'farine'), isEmpty);
      expect(filterRecipes(all, query: 'farine').map((r) => r.title), ['Tarte aux pommes']);
    });
  });
}
