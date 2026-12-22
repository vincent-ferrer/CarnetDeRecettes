import 'package:carnet_de_recettes/domain/recipe_format.dart';
import 'package:carnet_de_recettes/domain/text_utils.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  group('folded', () {
    test('supprime casse et accents', () {
      expect(folded('Éclair à la crème'), 'eclair a la creme');
      expect(folded('  CRÈME  '), 'creme');
    });
    test('tri alphabétique sans accents', () {
      final list = ['Tarte', 'éclair', 'Beurre']..sort(compareText);
      expect(list, ['Beurre', 'éclair', 'Tarte']);
    });
  });

  group('durationText', () {
    test('formats', () {
      expect(durationText(0), '—');
      expect(durationText(45), '45 min');
      expect(durationText(60), '1 h');
      expect(durationText(75), '1 h 15');
    });
  });

  group('formatDateFr', () {
    test('date lisible', () {
      expect(formatDateFr(DateTime(2026, 12, 3, 12)), '3 déc. 2026');
      expect(formatDateFr(DateTime(2026, 3, 15, 12)), '15 mars 2026');
    });
  });

  group('ServingUnit.label', () {
    test('pluriel automatique', () {
      expect(ServingUnit.label('personne', 1), 'personne');
      expect(ServingUnit.label('personne', 2), 'personnes');
      expect(ServingUnit.label('biscuit', 24), 'biscuits');
      expect(ServingUnit.label('', 3), 'personnes');
      expect(ServingUnit.label('noix', 2), 'noix');
      expect(ServingUnit.label('part', 2), 'parts');
    });
  });

  group('Recipe', () {
    test('identifiants et lignes de résumé', () {
      final r = makeRecipe();
      expect(r.idString, 'a3f9c2e1000040008000000000000001');
      expect(r.shortId, 'a3f9c2e1');
      expect(r.servingsText, '4 personnes');
      expect(r.metaLine, 'Plat · 4 personnes · 1 h 15');
    });
    test('recette sans catégorie ni temps', () {
      final r = makeRecipe(category: '', prepMinutes: 0, cookMinutes: 0);
      expect(r.metaLine, 'Sans catégorie · 4 personnes');
    });
  });
}
