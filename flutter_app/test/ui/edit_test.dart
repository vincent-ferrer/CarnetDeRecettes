import 'dart:convert';
import 'dart:typed_data';

import 'package:carnet_de_recettes/app/app_controller.dart';
import 'package:carnet_de_recettes/services/photo_service.dart';
import 'package:carnet_de_recettes/storage/storage.dart';
import 'package:carnet_de_recettes/ui/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

class FakePhotoService implements PhotoService {
  FakePhotoService(this.next);

  Uint8List? next;

  @override
  Future<Uint8List?> pickPhoto() async => next;
}

// Image PNG de 1 pixel, valide.
final Uint8List tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

void bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<AppController> emptyController(WidgetTester tester, MemoryStorage storage) async {
  final c = await tester.runAsync(() async {
    final controller = AppController(storage);
    await controller.load();
    return controller;
  });
  return c!;
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

Future<void> openEditor(WidgetTester tester, AppController c, {PhotoService? photos}) async {
  await tester.pumpWidget(CarnetApp(controller: c, photoService: photos ?? const UnavailablePhotoService()));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('add-recipe')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('créer une recette complète', (tester) async {
    bigScreen(tester);
    final storage = MemoryStorage();
    final c = await emptyController(tester, storage);
    await openEditor(tester, c);

    // Sans titre ni catégorie : impossible d'enregistrer.
    FilledButton save() => tester.widget<FilledButton>(find.byKey(const ValueKey('save-recipe')));
    expect(save().onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('edit-title')), 'Crêpes');
    await tester.pump();
    expect(save().onPressed, isNull);
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Dessert'));
    expect(save().onPressed, isNotNull);

    // Portions : quantité et nouvelle unité.
    await tester.enterText(find.byKey(const ValueKey('servings-field')), '24');
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('new-unit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('prompt-field')), 'crêpe');
    await tester.tap(find.byKey(const ValueKey('prompt-confirm')));
    await tester.pumpAndSettle();

    // Temps : saisie à la minute, puis pas de 5 minutes.
    await tester.enterText(find.byKey(const ValueKey('cook-field')), '47');
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('cook-plus')));
    await tapVisible(tester, find.byKey(const ValueKey('prep-plus')));
    await tapVisible(tester, find.byKey(const ValueKey('prep-plus')));

    // Ingrédients : un rempli, un vide (ignoré à l'enregistrement).
    await tapVisible(tester, find.byKey(const ValueKey('add-ingredient')));
    await tester.enterText(find.byKey(const ValueKey('ingredient-qty-0')), '250');
    await tester.enterText(find.byKey(const ValueKey('ingredient-name-0')), 'Farine');
    await tapVisible(tester, find.byKey(const ValueKey('add-ingredient')));

    // Étapes : une avec minuteur.
    await tapVisible(tester, find.byKey(const ValueKey('add-step')));
    await tester.enterText(find.byKey(const ValueKey('step-text-0')), 'Mélanger.');
    await tapVisible(tester, find.byKey(const ValueKey('step-timer-add-0')));
    await tapVisible(tester, find.byKey(const ValueKey('step-timer-0-plus')));

    // Étiquette et notes.
    await tester.enterText(find.byKey(const ValueKey('tag-input')), 'rapide');
    await tapVisible(tester, find.byKey(const ValueKey('tag-add')));
    await tester.enterText(find.byKey(const ValueKey('edit-notes')), 'Bien reposer la pâte.');
    await tester.pump();

    await tapVisible(tester, find.byKey(const ValueKey('save-recipe')));
    await tester.pumpAndSettle();

    final r = c.library.recipes.single;
    expect(r.title, 'Crêpes');
    expect(r.category, 'Dessert');
    expect(r.servings, 24);
    expect(r.servingsUnit, 'crêpe');
    expect(c.library.servingUnits, contains('crêpe'));
    expect(r.prepMinutes, 10);
    expect(r.cookMinutes, 52);
    expect(r.ingredients, hasLength(1));
    expect(r.ingredients.single.name, 'Farine');
    expect(r.ingredients.single.quantity, '250');
    expect(r.steps, hasLength(1));
    expect(r.steps.single.text, 'Mélanger.');
    expect(r.steps.single.timerMinutes, 11);
    expect(r.tags, ['rapide']);
    expect(r.notes, 'Bien reposer la pâte.');
    // De retour sur la liste, la recette apparaît.
    expect(find.text('Crêpes'), findsOneWidget);
  });

  testWidgets('nouvelle catégorie depuis le formulaire', (tester) async {
    bigScreen(tester);
    final c = await emptyController(tester, MemoryStorage());
    await openEditor(tester, c);
    await tapVisible(tester, find.byKey(const ValueKey('new-category')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('prompt-field')), 'Boissons');
    await tester.tap(find.byKey(const ValueKey('prompt-confirm')));
    await tester.pumpAndSettle();
    expect(c.library.categories, contains('Boissons'));
    await tester.enterText(find.byKey(const ValueKey('edit-title')), 'Limonade');
    await tester.pump();
    final save = tester.widget<FilledButton>(find.byKey(const ValueKey('save-recipe')));
    expect(save.onPressed, isNotNull);
  });

  testWidgets('modifier une recette existante', (tester) async {
    bigScreen(tester);
    final storage = MemoryStorage();
    final c = await emptyController(tester, storage);
    await tester.runAsync(() => c.upsert(makeRecipe()));
    await tester.pumpWidget(CarnetApp(controller: c));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Poulet rôti au citron'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('more-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();

    expect(find.text('Modifier la recette'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Poulet rôti au citron'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('edit-title')), 'Poulet rôti');
    await tester.pump();
    await tapVisible(tester, find.byKey(const ValueKey('save-recipe')));
    await tester.pumpAndSettle();

    expect(c.library.recipes, hasLength(1));
    expect(c.library.recipes.single.id, 'a3f9c2e1-0000-4000-8000-000000000001');
    expect(c.library.recipes.single.title, 'Poulet rôti');
    expect(c.library.recipes.single.ingredients, hasLength(3));
    expect(find.text('Poulet rôti'), findsOneWidget);
  });

  testWidgets('ajouter une photo à une recette', (tester) async {
    bigScreen(tester);
    final storage = MemoryStorage();
    final c = await emptyController(tester, storage);
    await openEditor(tester, c, photos: FakePhotoService(tinyPng));
    await tester.enterText(find.byKey(const ValueKey('edit-title')), 'Salade');
    await tapVisible(tester, find.widgetWithText(ChoiceChip, 'Entrée'));
    await tapVisible(tester, find.byKey(const ValueKey('pick-photo')));
    await tester.pump();
    expect(find.byKey(const ValueKey('remove-photo')), findsOneWidget);
    await tapVisible(tester, find.byKey(const ValueKey('save-recipe')));
    await tester.pumpAndSettle();
    expect(c.library.recipes.single.photoFile, isNotNull);
    expect(storage.photos, hasLength(1));
    expect(storage.photos.values.single, tinyPng);
  });

  testWidgets('annuler ne crée rien', (tester) async {
    bigScreen(tester);
    final c = await emptyController(tester, MemoryStorage());
    await openEditor(tester, c);
    await tester.enterText(find.byKey(const ValueKey('edit-title')), 'Brouillon');
    await tester.tap(find.byKey(const ValueKey('cancel-edit')));
    await tester.pumpAndSettle();
    expect(c.library.recipes, isEmpty);
  });
}
