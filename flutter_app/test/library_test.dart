import 'package:carnet_de_recettes/domain/library.dart';
import 'package:carnet_de_recettes/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  libraryOrderTests();
  group('Library : recettes', () {
    test('upsert crée la catégorie et l\'unité manquantes, et date la modification', () {
      final lib = Library();
      final now = DateTime.utc(2026, 12, 20, 8);
      lib.upsert(makeRecipe(category: 'Boisson', servingsUnit: 'verre'), now: now);
      expect(lib.categories, contains('Boisson'));
      expect(lib.servingUnits, contains('verre'));
      expect(lib.recipes.single.modifiedAt, now);
      lib.upsert(lib.recipes.single.copyWith(title: 'Autre titre'), now: now);
      expect(lib.recipes, hasLength(1));
      expect(lib.recipes.single.title, 'Autre titre');
    });

    test('duplicate : nouveaux identifiants, titre « (copie) », non favorite', () {
      final lib = Library();
      lib.upsert(makeRecipe(isFavorite: true));
      final copy = lib.duplicate(lib.recipes.single.id);
      expect(lib.recipes, hasLength(2));
      expect(copy.title, 'Poulet rôti au citron (copie)');
      expect(copy.isFavorite, isFalse);
      expect(copy.id, isNot(lib.recipes.first.id));
      expect(copy.ingredients.first.id, isNot(lib.recipes.first.ingredients.first.id));
      expect(copy.steps.first.id, isNot(lib.recipes.first.steps.first.id));
    });

    test('toggleFavorite et delete', () {
      final lib = Library(recipes: [makeRecipe()]);
      lib.toggleFavorite(lib.recipes.single.id);
      expect(lib.recipes.single.isFavorite, isTrue);
      lib.delete(lib.recipes.single.id);
      expect(lib.recipes, isEmpty);
    });
  });

  group('Library : catégories, unités, étiquettes', () {
    test('renommer une catégorie met à jour les recettes', () {
      final lib = Library(recipes: [makeRecipe()]);
      lib.renameCategory('Plat', 'Plats');
      expect(lib.categories, contains('Plats'));
      expect(lib.recipes.single.category, 'Plats');
      lib.renameCategory('Plats', 'dessert'); // existe déjà (sans casse) : refusé
      expect(lib.categories, contains('Plats'));
    });

    test('supprimer une catégorie déplace ses recettes', () {
      final lib = Library(recipes: [makeRecipe()]);
      lib.deleteCategory('Plat', moveTo: 'Dessert');
      expect(lib.categories, isNot(contains('Plat')));
      expect(lib.recipes.single.category, 'Dessert');
    });

    test('on garde toujours au moins une catégorie', () {
      final lib = Library(categories: ['Plat'], recipes: [makeRecipe()]);
      lib.deleteCategory('Plat', moveTo: 'Plat');
      expect(lib.categories, ['Plat']);
    });

    test('unités de portions : renommer et supprimer', () {
      final lib = Library(recipes: [makeRecipe(servingsUnit: 'part')]);
      lib.renameServingUnit('part', 'portion');
      expect(lib.servingUnits, contains('portion'));
      expect(lib.recipes.single.servingsUnit, 'portion');
      lib.deleteServingUnit('portion', moveTo: 'biscuit');
      expect(lib.servingUnits, isNot(contains('portion')));
      expect(lib.recipes.single.servingsUnit, 'biscuit');
    });

    test('étiquettes : renommer sans doublon, supprimer', () {
      final lib = Library(recipes: [makeRecipe(tags: const ['a', 'b'])]);
      lib.renameTag('a', 'b');
      expect(lib.recipes.single.tags, ['b']);
      lib.deleteTag('b');
      expect(lib.recipes.single.tags, isEmpty);
    });

    test('allTags : sans doublon, trié', () {
      final lib = Library(recipes: [
        makeRecipe(tags: const ['Zèbre', 'beurre']),
        makeRecipe(id: 'x-2', tags: const ['Beurre', 'beurre']),
      ]);
      expect(lib.allTags, ['Beurre', 'beurre', 'Zèbre']);
    });
  });

  group('Library : persistance JSON', () {
    test('aller-retour', () {
      final lib = Library(recipes: [makeRecipe()]);
      final again = Library.decode(lib.encode());
      expect(again.categories, lib.categories);
      expect(again.servingUnits, lib.servingUnits);
      expect(again.recipes.single, lib.recipes.single);
    });

    test('fichier ancien sans unités : valeurs par défaut', () {
      final lib = Library.decode('{"categories":["Plat"],"recipes":[]}');
      expect(lib.categories, ['Plat']);
      expect(lib.servingUnits, ['personne', 'part', 'biscuit']);
    });
  });

  group('Library : import d\'une sauvegarde', () {
    late Library lib;
    late Recipe local1;
    late Recipe local2;
    late Recipe local3;
    late BackupFile backup;

    setUp(() {
      local1 = makeRecipe();
      local2 = makeRecipe(id: 'b0000000-0000-4000-8000-000000000002', title: 'Velouté', category: 'Entrée');
      local3 = makeRecipe(id: 'c0000000-0000-4000-8000-000000000003', title: 'Tarte aux pommes', category: 'Dessert');
      lib = Library(recipes: [local1, local2, local3]);
      backup = BackupFile(
        servingUnits: const ['biscuit', 'tranche'],
        recipes: [
          // identique, seule la date de modification change
          local1.copyWith(modifiedAt: DateTime.utc(2026, 12, 15)),
          // même identifiant, notes différentes : conflit
          local2.copyWith(notes: 'Ajouter de la muscade'),
          // nouvelle recette
          makeRecipe(id: 'd0000000-0000-4000-8000-000000000004', title: 'Soupe', category: 'Entrée'),
          // même titre (sans accents ni casse), autre identifiant : doublon possible
          makeRecipe(id: 'e0000000-0000-4000-8000-000000000005', title: 'TARTE AUX POMMES', category: 'Dessert'),
        ],
      );
    });

    test('analyse', () {
      final a = lib.analyze(backup);
      expect(a.identicalCount, 1);
      expect(a.conflicts, hasLength(1));
      expect(a.conflicts.single.differences, ['notes']);
      expect(a.added.map((r) => r.title), ['Soupe']);
      expect(a.possibleDuplicates, hasLength(1));
      expect(a.possibleDuplicates.single.local.id, local3.id);
    });

    test('choix : fichier pour le conflit, garder les deux pour le doublon', () {
      final a = lib.analyze(backup);
      final s = lib.apply(
        a,
        conflictChoices: {a.conflicts.single.id: ConflictChoice.takeFile},
        duplicateChoices: {a.possibleDuplicates.single.id: DuplicateChoice.keepBoth},
      );
      expect(s.message, '2 recette(s) ajoutée(s), 1 mise(s) à jour, 1 ignorée(s).');
      expect(lib.recipes, hasLength(5));
      expect(lib.recipes.firstWhere((r) => r.id == local2.id).notes, 'Ajouter de la muscade');
      expect(lib.servingUnits, contains('tranche'));
      expect(s.importedRecipes, hasLength(3));
    });

    test('sans choix : on garde les données locales', () {
      final a = lib.analyze(backup);
      final s = lib.apply(a);
      expect(s.message, '1 recette(s) ajoutée(s), 0 mise(s) à jour, 3 ignorée(s).');
      expect(lib.recipes, hasLength(4));
      expect(lib.recipes.firstWhere((r) => r.id == local2.id).notes, '');
    });

    test('remplacer le doublon par la version du fichier', () {
      final a = lib.analyze(backup);
      lib.apply(a, duplicateChoices: {a.possibleDuplicates.single.id: DuplicateChoice.replaceWithFile});
      expect(lib.recipes.any((r) => r.id == local3.id), isFalse);
      expect(lib.recipes.any((r) => r.id == 'e0000000-0000-4000-8000-000000000005'), isTrue);
    });

    test('importer deux fois la même sauvegarde ne crée aucun doublon', () {
      final first = lib.analyze(backup);
      lib.apply(
        first,
        conflictChoices: {first.conflicts.single.id: ConflictChoice.takeFile},
        duplicateChoices: {first.possibleDuplicates.single.id: DuplicateChoice.keepBoth},
      );
      final count = lib.recipes.length;
      final second = lib.analyze(backup);
      expect(second.added, isEmpty);
      expect(second.conflicts, isEmpty);
      lib.apply(second);
      expect(lib.recipes, hasLength(count));
    });
  });
}

void libraryOrderTests() {
  group('Library : ordre des catégories', () {
    test('moveCategory', () {
      final lib = Library();
      lib.moveCategory(0, 2);
      expect(lib.categories, ['Apéritif', 'Plat', 'Entrée', 'Dessert']);
      lib.moveCategory(3, 0);
      expect(lib.categories, ['Dessert', 'Apéritif', 'Plat', 'Entrée']);
      lib.moveCategory(9, 0);
      expect(lib.categories, ['Dessert', 'Apéritif', 'Plat', 'Entrée']);
    });
  });
}
