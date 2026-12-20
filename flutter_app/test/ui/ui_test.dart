import 'package:carnet_de_recettes/app/app_controller.dart';
import 'package:carnet_de_recettes/domain/models.dart';
import 'package:carnet_de_recettes/storage/storage.dart';
import 'package:carnet_de_recettes/ui/app.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

Future<AppController> seeded(WidgetTester tester, {bool pouletFavori = false}) async {
  final controller = await tester.runAsync(() async {
    final c = AppController(MemoryStorage());
    await c.load();
    await c.upsert(makeRecipe(isFavorite: pouletFavori));
    await c.upsert(makeRecipe(
      id: 'c0000000-0000-4000-8000-000000000003',
      title: 'Tarte aux pommes',
      category: 'Dessert',
      tags: const ['Goûter'],
      ingredients: const [Ingredient(id: 't-1', quantity: '6', unit: '', name: 'Pommes')],
    ));
    return c;
  });
  return controller!;
}

void bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> openApp(WidgetTester tester, AppController c) async {
  await tester.pumpWidget(CarnetApp(controller: c));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la liste affiche les recettes avec leur résumé', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester);
    await openApp(tester, c);
    expect(find.text('Poulet rôti au citron'), findsOneWidget);
    expect(find.text('Tarte aux pommes'), findsOneWidget);
    expect(find.text('Plat · 4 personnes · 1 h 15'), findsOneWidget);
    expect(find.text('Dessert · 4 personnes · 1 h 15'), findsOneWidget);
  });

  testWidgets('la recherche filtre la liste', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester);
    await openApp(tester, c);
    await tester.enterText(find.byType(TextField).first, 'tarte');
    await tester.pump();
    expect(find.text('Poulet rôti au citron'), findsNothing);
    expect(find.text('Tarte aux pommes'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'a3f9');
    await tester.pump();
    expect(find.text('Poulet rôti au citron'), findsOneWidget);
    expect(find.text('Tarte aux pommes'), findsNothing);
  });

  testWidgets('le filtre par catégorie fonctionne', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester);
    await openApp(tester, c);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Dessert').first);
    await tester.pump();
    expect(find.text('Poulet rôti au citron'), findsNothing);
    expect(find.text('Tarte aux pommes'), findsOneWidget);
  });

  testWidgets('l\'onglet Favoris ne montre que les favoris', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester, pouletFavori: true);
    await openApp(tester, c);
    await tester.tap(find.byIcon(Icons.star_border));
    await tester.pumpAndSettle();
    expect(find.text('Poulet rôti au citron'), findsOneWidget);
    expect(find.text('Tarte aux pommes'), findsNothing);
  });

  testWidgets('la fiche recalcule les quantités selon les portions', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester);
    await openApp(tester, c);
    await tester.tap(find.text('Poulet rôti au citron'));
    await tester.pumpAndSettle();

    expect(find.text('1,6 kg'), findsOneWidget);
    expect(find.text('4 personnes'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('servings-plus')));
    await tester.pump();
    expect(find.text('5 personnes'), findsOneWidget);
    expect(find.text('2 kg'), findsOneWidget);
    expect(find.text('2 ½'), findsOneWidget);
    expect(find.text('5 gousses'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('servings-reset')));
    await tester.pump();
    expect(find.text('1,6 kg'), findsOneWidget);
    expect(find.text('4 personnes'), findsOneWidget);
  });

  testWidgets('la fiche : favori', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester);
    await openApp(tester, c);
    await tester.tap(find.text('Poulet rôti au citron'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('favorite-button')));
    await tester.pump();
    expect(c.library.recipes.firstWhere((r) => r.title == 'Poulet rôti au citron').isFavorite, isTrue);
  });

  testWidgets('données illisibles : bandeau et bouton pour repartir de zéro', (tester) async {
    bigScreen(tester);
    final c = (await tester.runAsync(() async {
      final controller = AppController(MemoryStorage()..library = 'pas du json');
      await controller.load();
      return controller;
    }))!;
    await openApp(tester, c);
    expect(find.textContaining('illisible'), findsOneWidget);
    await tester.tap(find.text('Repartir d’une bibliothèque vide'));
    await tester.pumpAndSettle();
    expect(c.writesBlocked, isFalse);
    expect(find.textContaining('illisible'), findsNothing);
  });

  testWidgets('identifiant copiable depuis la fiche', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await openApp(tester, c);
    await tester.tap(find.text('Poulet rôti au citron'));
    await tester.pumpAndSettle();
    expect(find.text('ID a3f9c2e1'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('copy-id')));
    await tester.pump();
    expect(copied, 'a3f9c2e1-0000-4000-8000-000000000001');
  });
}
