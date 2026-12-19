import 'package:carnet_de_recettes/domain/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const String swiftBackup = '''
{"version":1,"exportedAt":"2026-12-13T10:00:00Z","categories":["Plat"],
 "recipes":[{"id":"E621E1F8-C36C-495A-93FC-0C247A3E6E5F","title":"Quiche","category":"Plat",
 "tags":[],"servings":6,"prepMinutes":15,"cookMinutes":35,
 "ingredients":[{"id":"11111111-1111-4111-8111-111111111111","quantity":"200","unit":"g","name":"Farine"}],
 "steps":[{"id":"22222222-2222-4222-8222-222222222222","text":"Mélanger.","timerMinutes":10}],
 "notes":"","isFavorite":false,"modifiedAt":"2026-12-12T08:30:00Z"}],
 "photos":{}}
''';

void main() {
  test('formatIso : pas de fraction de seconde', () {
    expect(formatIso(DateTime.utc(2026, 1, 2, 3, 4, 5)), '2026-01-02T03:04:05Z');
  });

  test('lecture d\'une ancienne sauvegarde (sans unité de portions)', () {
    final b = BackupFile.decode(swiftBackup);
    expect(b.version, 1);
    expect(b.exportedAt, DateTime.utc(2026, 12, 13, 10));
    expect(b.servingUnits, isEmpty);
    expect(b.recipes, hasLength(1));
    final r = b.recipes.single;
    expect(r.id, 'e621e1f8-c36c-495a-93fc-0c247a3e6e5f');
    expect(r.servingsUnit, 'personne');
    expect(r.servings, 6);
    expect(r.steps.single.timerMinutes, 10);
    expect(r.ingredients.single.name, 'Farine');
    expect(r.modifiedAt, DateTime.utc(2026, 12, 12, 8, 30));
  });

  test('écriture : identifiants en majuscules, dates sans fraction', () {
    final r = BackupFile.decode(swiftBackup).recipes.single;
    final json = r.toJson();
    expect(json['id'], 'E621E1F8-C36C-495A-93FC-0C247A3E6E5F');
    expect(json['modifiedAt'], '2026-12-12T08:30:00Z');
    expect(json.containsKey('photoFile'), isFalse);
  });

  test('aller-retour JSON d\'une recette', () {
    final r = makeRecipe(photoFile: 'photo.jpg', notes: 'Astuce', isFavorite: true);
    final back = Recipe.fromJson(r.toJson());
    expect(back, r);
  });

  test('étape sans minuteur : la clé est omise', () {
    final s = RecipeStep.create(text: 'Mélanger');
    expect(s.toJson().containsKey('timerMinutes'), isFalse);
  });

  test('fichiers invalides', () {
    expect(() => BackupFile.decode('[]'), throwsFormatException);
    expect(() => BackupFile.decode('pas du json'), throwsFormatException);
    final empty = BackupFile.decode('{}');
    expect(empty.recipes, isEmpty);
    expect(empty.version, 1);
  });

  test('aller-retour d\'une sauvegarde complète', () {
    final backup = BackupFile(
      exportedAt: DateTime.utc(2026, 12, 14, 9),
      categories: const ['Plat'],
      servingUnits: const ['personne', 'biscuit'],
      recipes: [makeRecipe(photoFile: 'p.jpg')],
      photos: const {'p.jpg': 'AAAA'},
    );
    final again = BackupFile.decode(backup.encode());
    expect(again.exportedAt, backup.exportedAt);
    expect(again.servingUnits, ['personne', 'biscuit']);
    expect(again.photos, {'p.jpg': 'AAAA'});
    expect(again.recipes.single, backup.recipes.single);
  });
}
