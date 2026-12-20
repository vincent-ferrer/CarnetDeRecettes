import 'dart:typed_data';

import 'package:carnet_de_recettes/app/app_controller.dart';
import 'package:carnet_de_recettes/domain/library.dart';
import 'package:carnet_de_recettes/storage/storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Uint8List bytes(List<int> v) => Uint8List.fromList(v);

Future<AppController> newController(MemoryStorage storage) async {
  final c = AppController(storage);
  await c.load();
  return c;
}

void main() {
  group('chargement et enregistrement', () {
    test('premier lancement : bibliothèque vide, sans problème', () async {
      final c = await newController(MemoryStorage());
      expect(c.loaded, isTrue);
      expect(c.library.recipes, isEmpty);
      expect(c.loadProblem, isNull);
      expect(c.recoveredFromBackup, isFalse);
    });

    test('une recette enregistrée est retrouvée au lancement suivant', () async {
      final storage = MemoryStorage();
      final c = await newController(storage);
      await c.upsert(makeRecipe(id: 'r1'));
      final c2 = await newController(storage);
      expect(c2.library.recipes.single.id, 'r1');
      expect(c2.library.recipes.single.title, 'Poulet rôti au citron');
    });

    test('fichier illisible : la version précédente est utilisée', () async {
      final storage = MemoryStorage();
      final c = await newController(storage);
      await c.upsert(makeRecipe(id: 'r1'));
      await c.upsert(makeRecipe(id: 'r2', title: 'Autre'));
      // La sauvegarde automatique contient maintenant seulement r1.
      storage.library = 'pas du json';
      final c2 = await newController(storage);
      expect(c2.recoveredFromBackup, isTrue);
      expect(c2.loadProblem, isNull);
      expect(c2.library.recipes.map((r) => r.id), ['r1']);
    });

    test('fichier illisible sans sauvegarde : écritures bloquées', () async {
      final storage = MemoryStorage()..library = 'pas du json';
      final c = await newController(storage);
      expect(c.writesBlocked, isTrue);
      expect(c.loadProblem, isNotNull);
      await expectLater(c.upsert(makeRecipe()), throwsStateError);
      expect(storage.library, 'pas du json');
      c.startFresh();
      expect(c.writesBlocked, isFalse);
      await c.upsert(makeRecipe());
      expect(storage.library, isNot('pas du json'));
    });
  });

  group('photos', () {
    test('ajout, remplacement, retrait et suppression', () async {
      final storage = MemoryStorage();
      final c = await newController(storage);
      await c.upsert(makeRecipe(id: 'r1'), photo: PhotoChange.set(bytes([1, 2, 3])));
      final first = c.library.recipes.single.photoFile;
      expect(first, isNotNull);
      expect(await storage.readPhoto(first!), [1, 2, 3]);

      await c.upsert(c.library.recipes.single, photo: PhotoChange.set(bytes([9])));
      final second = c.library.recipes.single.photoFile;
      expect(second, isNot(first));
      expect(storage.photos.containsKey(first), isFalse);
      expect(storage.photos, hasLength(1));

      await c.upsert(c.library.recipes.single);
      expect(c.library.recipes.single.photoFile, second);
      expect(storage.photos, hasLength(1));

      await c.upsert(c.library.recipes.single, photo: const PhotoChange.remove());
      expect(c.library.recipes.single.photoFile, isNull);
      expect(storage.photos, isEmpty);

      await c.upsert(c.library.recipes.single, photo: PhotoChange.set(bytes([4])));
      expect(storage.photos, hasLength(1));
      await c.delete('r1');
      expect(c.library.recipes, isEmpty);
      expect(storage.photos, isEmpty);
    });

    test('duplication : la photo est copiée sous un autre nom', () async {
      final storage = MemoryStorage();
      final c = await newController(storage);
      await c.upsert(makeRecipe(id: 'r1'), photo: PhotoChange.set(bytes([7, 7])));
      final copy = await c.duplicate('r1');
      expect(c.library.recipes, hasLength(2));
      final original = c.recipeById('r1')!;
      expect(copy.photoFile, isNotNull);
      expect(copy.photoFile, isNot(original.photoFile));
      expect(await storage.readPhoto(copy.photoFile!), [7, 7]);
      expect(storage.photos, hasLength(2));
    });

    test('nettoyage des photos orphelines', () async {
      final storage = MemoryStorage();
      final c = await newController(storage);
      await c.upsert(makeRecipe(id: 'r1'), photo: PhotoChange.set(bytes([1])));
      storage.photos['orpheline.jpg'] = bytes([5]);
      await c.cleanupOrphanPhotos();
      expect(storage.photos, hasLength(1));
      expect(storage.photos.containsKey('orpheline.jpg'), isFalse);
    });
  });

  group('sauvegarde et import', () {
    test('export puis import dans une application vide, photos comprises', () async {
      final source = await newController(MemoryStorage());
      await source.upsert(makeRecipe(id: 'r1'), photo: PhotoChange.set(bytes([1, 2, 3])));
      final text = await source.exportBackup();

      final targetStorage = MemoryStorage();
      final target = await newController(targetStorage);
      final analysis = target.analyzeBackup(text);
      expect(analysis.added, hasLength(1));
      final summary = await target.applyImport(analysis);
      expect(summary.message, '1 recette(s) ajoutée(s), 0 mise(s) à jour, 0 ignorée(s).');
      final imported = target.library.recipes.single;
      expect(imported.id, 'r1');
      expect(await targetStorage.readPhoto(imported.photoFile!), [1, 2, 3]);

      // Un second import de la même sauvegarde ne change rien.
      final again = target.analyzeBackup(text);
      expect(again.added, isEmpty);
      expect(again.conflicts, isEmpty);
      expect(again.identicalCount, 1);
    });

    test('import avec conflit : choix de la version du fichier, photo comprise', () async {
      final source = await newController(MemoryStorage());
      await source.upsert(makeRecipe(id: 'r1', notes: 'Version du fichier'), photo: PhotoChange.set(bytes([8, 8])));
      final text = await source.exportBackup();

      final targetStorage = MemoryStorage();
      final target = await newController(targetStorage);
      await target.upsert(makeRecipe(id: 'r1', notes: 'Version locale'));
      final analysis = target.analyzeBackup(text);
      expect(analysis.conflicts, hasLength(1));
      await target.applyImport(analysis, conflictChoices: {'r1': ConflictChoice.takeFile});
      final r = target.recipeById('r1')!;
      expect(r.notes, 'Version du fichier');
      expect(await targetStorage.readPhoto(r.photoFile!), [8, 8]);
    });

    test('nom de photo dangereux dans un fichier : photo ignorée', () async {
      final storage = MemoryStorage();
      final c = await newController(storage);
      const evil =
          '{"recipes":[{"id":"x1","title":"Piégée","category":"Plat","photoFile":"../evil.jpg"}],'
          '"photos":{"../evil.jpg":"AAAA"}}';
      final analysis = c.analyzeBackup(evil);
      await c.applyImport(analysis);
      expect(c.recipeById('x1'), isNotNull);
      expect(c.recipeById('x1')!.photoFile, isNull);
      expect(storage.photos, isEmpty);
    });

    test('fichier qui n\'est pas une sauvegarde', () async {
      final c = await newController(MemoryStorage());
      expect(() => c.analyzeBackup('[1,2]'), throwsFormatException);
    });
  });

  group('catégories et étiquettes', () {
    test('les modifications sont enregistrées', () async {
      final storage = MemoryStorage();
      final c = await newController(storage);
      await c.upsert(makeRecipe(id: 'r1'));
      await c.renameCategory('Plat', 'Plats');
      var c2 = await newController(storage);
      expect(c2.library.recipes.single.category, 'Plats');
      await c2.addServingUnit('tranche');
      await c2.renameTag('Au four', 'Four');
      c2 = await newController(storage);
      expect(c2.library.servingUnits, contains('tranche'));
      expect(c2.library.recipes.single.tags, ['Four']);
    });
  });
}
