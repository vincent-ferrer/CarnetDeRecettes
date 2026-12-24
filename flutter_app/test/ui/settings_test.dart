import 'dart:typed_data';

import 'package:carnet_de_recettes/app/app_controller.dart';
import 'package:carnet_de_recettes/domain/models.dart';
import 'package:carnet_de_recettes/domain/settings.dart';
import 'package:carnet_de_recettes/services/app_info.dart';
import 'package:carnet_de_recettes/services/file_service.dart';
import 'package:carnet_de_recettes/storage/storage.dart';
import 'package:carnet_de_recettes/ui/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

class FakeFiles implements FileService {
  String? textToPick;
  bool failToRead = false;
  final List<String> savedNames = [];
  final List<String> savedTexts = [];

  @override
  Future<String?> pickBackupText() async {
    if (failToRead) throw const FormatException('illisible');
    return textToPick;
  }

  @override
  Future<bool> saveBackup(String fileName, String text) async {
    savedNames.add(fileName);
    savedTexts.add(text);
    return true;
  }

  @override
  Future<bool> saveBytes(String fileName, Uint8List bytes) async => true;
}

class FakeInfo implements AppInfo {
  @override
  Future<AppVersion> version() async => const AppVersion('0.3.0', '12');
}

const String pouletId = 'a3f9c2e1-0000-4000-8000-000000000001';
const String tarteId = 'c0000000-0000-4000-8000-000000000003';

void bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Recipe tarte({String id = tarteId}) => makeRecipe(
      id: id,
      title: 'Tarte aux pommes',
      category: 'Dessert',
      tags: const ['Goûter'],
      ingredients: const [Ingredient(id: 't-1', quantity: '6', unit: '', name: 'Pommes')],
    );

Future<AppController> seeded(WidgetTester tester, MemoryStorage storage) async {
  final c = await tester.runAsync(() async {
    final controller = AppController(storage);
    await controller.load();
    await controller.upsert(makeRecipe());
    await controller.upsert(tarte());
    return controller;
  });
  return c!;
}

/// Texte d'une sauvegarde contenant [recipes], produit par une autre « installation ».
Future<String> backupOf(WidgetTester tester, List<Recipe> recipes) async {
  final text = await tester.runAsync(() async {
    final other = AppController(MemoryStorage());
    await other.load();
    for (final r in recipes) {
      await other.upsert(r);
    }
    return other.exportBackup();
  });
  return text!;
}

Future<void> openSettings(WidgetTester tester, AppController c, FakeFiles files) async {
  await tester.pumpWidget(CarnetApp(controller: c, files: files, appInfo: FakeInfo()));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Réglages'));
  await tester.pumpAndSettle();
}

Future<void> typeInPrompt(WidgetTester tester, String text) async {
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('prompt-field')), text);
  await tester.tap(find.byKey(const ValueKey('prompt-confirm')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('apparence et version affichée', (tester) async {
    bigScreen(tester);
    final storage = MemoryStorage();
    final c = await seeded(tester, storage);
    await openSettings(tester, c, FakeFiles());

    expect(find.text('0.3.0 (compilation 12)'), findsOneWidget);
    await tester.tap(find.text('Sombre'));
    await tester.pumpAndSettle();
    expect(c.settings.appearance, AppearanceMode.dark);
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode, ThemeMode.dark);
    expect(storage.settings, contains('dark'));
    await tester.tap(find.text('Clair'));
    await tester.pumpAndSettle();
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode, ThemeMode.light);
  });

  group('catégories', () {
    testWidgets('ajouter et renommer', (tester) async {
      bigScreen(tester);
      final c = await seeded(tester, MemoryStorage());
      await openSettings(tester, c, FakeFiles());
      await tester.tap(find.byKey(const ValueKey('open-categories')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('manage-add')));
      await typeInPrompt(tester, 'Boissons');
      expect(c.library.categories, contains('Boissons'));
      expect(find.byKey(const ValueKey('manage-item-Boissons')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('manage-item-Entrée')));
      await typeInPrompt(tester, 'Entrées');
      expect(c.library.categories, contains('Entrées'));
      expect(c.library.categories, isNot(contains('Entrée')));
    });

    testWidgets('supprimer une catégorie utilisée : choix de la destination', (tester) async {
      bigScreen(tester);
      final c = await seeded(tester, MemoryStorage());
      await openSettings(tester, c, FakeFiles());
      await tester.tap(find.byKey(const ValueKey('open-categories')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('manage-delete-Plat')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('option-Dessert')));
      await tester.pumpAndSettle();
      expect(c.library.categories, isNot(contains('Plat')));
      expect(c.recipeById(pouletId)!.category, 'Dessert');
    });

    testWidgets('supprimer une catégorie sans recette', (tester) async {
      bigScreen(tester);
      final c = await seeded(tester, MemoryStorage());
      await openSettings(tester, c, FakeFiles());
      await tester.tap(find.byKey(const ValueKey('open-categories')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('manage-delete-Apéritif')));
      await tester.pumpAndSettle();
      expect(c.library.categories, isNot(contains('Apéritif')));
      expect(find.byKey(const ValueKey('manage-item-Apéritif')), findsNothing);
    });
  });

  testWidgets('unités de portions : ajouter, supprimer, déplacer', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester, MemoryStorage());
    await openSettings(tester, c, FakeFiles());
    await tester.tap(find.byKey(const ValueKey('open-units')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('manage-add')));
    await typeInPrompt(tester, 'tranche');
    expect(c.library.servingUnits, contains('tranche'));

    await tester.tap(find.byKey(const ValueKey('manage-delete-part')));
    await tester.pumpAndSettle();
    expect(c.library.servingUnits, isNot(contains('part')));

    await tester.tap(find.byKey(const ValueKey('manage-delete-personne')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('option-biscuit')));
    await tester.pumpAndSettle();
    expect(c.library.servingUnits, isNot(contains('personne')));
    expect(c.recipeById(pouletId)!.servingsUnit, 'biscuit');
    expect(c.recipeById(tarteId)!.servingsUnit, 'biscuit');
  });

  testWidgets('étiquettes : renommer et supprimer', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester, MemoryStorage());
    await openSettings(tester, c, FakeFiles());
    await tester.tap(find.byKey(const ValueKey('open-tags')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('manage-item-Au four')));
    await typeInPrompt(tester, 'Four');
    expect(c.recipeById(pouletId)!.tags, ['Four']);

    await tester.tap(find.byKey(const ValueKey('manage-delete-Goûter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirm-action')));
    await tester.pumpAndSettle();
    expect(c.recipeById(tarteId)!.tags, isEmpty);
  });

  testWidgets('exporter une sauvegarde', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester, MemoryStorage());
    final files = FakeFiles();
    await openSettings(tester, c, files);
    await tester.tap(find.byKey(const ValueKey('export-backup')));
    await tester.pumpAndSettle();

    expect(files.savedNames.single, matches(RegExp(r'^Carnet-de-recettes-\d{4}-\d{2}-\d{2}\.json$')));
    final backup = BackupFile.decode(files.savedTexts.single);
    expect(backup.recipes, hasLength(2));
    expect(find.text('Sauvegarde enregistrée'), findsOneWidget);
  });

  group('import', () {
    testWidgets('import simple : recettes nouvelles', (tester) async {
      bigScreen(tester);
      final c = await seeded(tester, MemoryStorage());
      final files = FakeFiles()
        ..textToPick = await backupOf(tester, [
          makeRecipe(id: 'd0000000-0000-4000-8000-000000000004', title: 'Soupe', category: 'Entrée'),
        ]);
      await openSettings(tester, c, files);
      await tester.tap(find.byKey(const ValueKey('import-backup')));
      await tester.pumpAndSettle();

      expect(find.text('Import terminé'), findsOneWidget);
      expect(find.text('1 recette(s) ajoutée(s), 0 mise(s) à jour, 0 ignorée(s).'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('message-ok')));
      await tester.pumpAndSettle();
      expect(c.library.recipes.any((r) => r.title == 'Soupe'), isTrue);
    });

    testWidgets('conflit : choisir la version du fichier', (tester) async {
      bigScreen(tester);
      final c = await seeded(tester, MemoryStorage());
      final files = FakeFiles()
        ..textToPick = await backupOf(tester, [makeRecipe(notes: 'Version du fichier')]);
      await openSettings(tester, c, files);
      await tester.tap(find.byKey(const ValueKey('import-backup')));
      await tester.pumpAndSettle();

      expect(find.text('Conflits d’import'), findsOneWidget);
      expect(find.text('Différences : notes'), findsOneWidget);
      expect(find.text('Terminer · 1 choix restant'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byKey(const ValueKey('finish-import'))).onPressed, isNull);

      await tester.tap(find.byKey(const ValueKey('conflict-$pouletId-file')));
      await tester.pump();
      expect(find.text('Terminer'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('finish-import')));
      await tester.pumpAndSettle();

      expect(find.text('0 recette(s) ajoutée(s), 1 mise(s) à jour, 0 ignorée(s).'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('message-ok')));
      await tester.pumpAndSettle();
      expect(c.recipeById(pouletId)!.notes, 'Version du fichier');
    });

    testWidgets('conflit : garder la version de l\'app', (tester) async {
      bigScreen(tester);
      final c = await seeded(tester, MemoryStorage());
      final files = FakeFiles()
        ..textToPick = await backupOf(tester, [makeRecipe(notes: 'Version du fichier')]);
      await openSettings(tester, c, files);
      await tester.tap(find.byKey(const ValueKey('import-backup')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('conflict-$pouletId-app')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('finish-import')));
      await tester.pumpAndSettle();
      expect(find.text('0 recette(s) ajoutée(s), 0 mise(s) à jour, 1 ignorée(s).'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('message-ok')));
      await tester.pumpAndSettle();
      expect(c.recipeById(pouletId)!.notes, '');
    });

    testWidgets('doublon possible : garder les deux', (tester) async {
      bigScreen(tester);
      final c = await seeded(tester, MemoryStorage());
      const otherId = 'e0000000-0000-4000-8000-000000000005';
      final files = FakeFiles()..textToPick = await backupOf(tester, [tarte(id: otherId)]);
      await openSettings(tester, c, files);
      await tester.tap(find.byKey(const ValueKey('import-backup')));
      await tester.pumpAndSettle();

      expect(find.text('Doublon possible'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('dup-$otherId-both')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('finish-import')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('message-ok')));
      await tester.pumpAndSettle();
      expect(c.library.recipes.where((r) => r.title == 'Tarte aux pommes'), hasLength(2));
    });

    testWidgets('annuler l\'écran de conflits ne change rien', (tester) async {
      bigScreen(tester);
      final c = await seeded(tester, MemoryStorage());
      final files = FakeFiles()
        ..textToPick = await backupOf(tester, [makeRecipe(notes: 'Version du fichier')]);
      await openSettings(tester, c, files);
      await tester.tap(find.byKey(const ValueKey('import-backup')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cancel-import')));
      await tester.pumpAndSettle();
      expect(find.text('Import terminé'), findsNothing);
      expect(c.recipeById(pouletId)!.notes, '');
    });

    testWidgets('fichier invalide', (tester) async {
      bigScreen(tester);
      final c = await seeded(tester, MemoryStorage());
      final files = FakeFiles()..textToPick = 'pas du json';
      await openSettings(tester, c, files);
      await tester.tap(find.byKey(const ValueKey('import-backup')));
      await tester.pumpAndSettle();
      expect(find.text('Fichier illisible'), findsOneWidget);
      expect(find.text('Ce fichier n’est pas une sauvegarde valide.'), findsOneWidget);
    });

    testWidgets('fichier non texte', (tester) async {
      bigScreen(tester);
      final c = await seeded(tester, MemoryStorage());
      final files = FakeFiles()..failToRead = true;
      await openSettings(tester, c, files);
      await tester.tap(find.byKey(const ValueKey('import-backup')));
      await tester.pumpAndSettle();
      expect(find.text('Fichier illisible'), findsOneWidget);
    });

    testWidgets('choix du fichier annulé : rien ne se passe', (tester) async {
      bigScreen(tester);
      final c = await seeded(tester, MemoryStorage());
      await openSettings(tester, c, FakeFiles());
      await tester.tap(find.byKey(const ValueKey('import-backup')));
      await tester.pumpAndSettle();
      expect(find.text('Import terminé'), findsNothing);
      expect(find.text('Fichier illisible'), findsNothing);
    });
  });
}
