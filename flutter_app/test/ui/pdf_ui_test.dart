import 'dart:typed_data';

import 'package:carnet_de_recettes/app/app_controller.dart';
import 'package:carnet_de_recettes/domain/models.dart';
import 'package:carnet_de_recettes/pdf/recipe_pdf.dart';
import 'package:carnet_de_recettes/services/pdf_service.dart';
import 'package:carnet_de_recettes/storage/storage.dart';
import 'package:carnet_de_recettes/ui/app.dart';
import 'package:carnet_de_recettes/ui/pdf_preview_page.dart';
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

class FakePdfService implements PdfService {
  final List<List<String>> calls = [];
  bool fail = false;

  @override
  Future<Uint8List> build({
    required List<Recipe> recipes,
    required List<String> categoryOrder,
    required PhotoLoader photoLoader,
  }) async {
    if (fail) throw Exception('panne');
    calls.add(recipes.map((r) => r.title).toList());
    return Uint8List.fromList([1, 2, 3]);
  }
}

class FakePresenter implements PdfPresenter {
  final List<String> names = [];

  @override
  Future<void> show(BuildContext context, {required Uint8List bytes, required String fileName}) async {
    names.add(fileName);
  }
}

void bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<AppController> seeded(WidgetTester tester, {String pouletTitle = 'Poulet rôti au citron'}) async {
  final c = await tester.runAsync(() async {
    final controller = AppController(MemoryStorage());
    await controller.load();
    await controller.upsert(makeRecipe(title: pouletTitle));
    await controller.upsert(makeRecipe(
      id: 'c0000000-0000-4000-8000-000000000003',
      title: 'Tarte aux pommes',
      category: 'Dessert',
    ));
    return controller;
  });
  return c!;
}

Future<void> open(WidgetTester tester, AppController c, FakePdfService service, FakePresenter presenter) async {
  await tester.pumpWidget(CarnetApp(controller: c, pdfService: service, pdfPresenter: presenter));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('exporter une recette depuis sa fiche', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester);
    final service = FakePdfService();
    final presenter = FakePresenter();
    await open(tester, c, service, presenter);
    await tester.tap(find.text('Poulet rôti au citron'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-pdf')));
    await tester.pumpAndSettle();
    expect(service.calls, [
      ['Poulet rôti au citron'],
    ]);
    expect(presenter.names, ['Poulet rôti au citron.pdf']);
  });

  testWidgets('le nom du fichier PDF est nettoyé', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester, pouletTitle: 'Pâtes 3/4: sauce "maison"');
    final service = FakePdfService();
    final presenter = FakePresenter();
    await open(tester, c, service, presenter);
    await tester.tap(find.text('Pâtes 3/4: sauce "maison"'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-pdf')));
    await tester.pumpAndSettle();
    expect(presenter.names.single, 'Pâtes 3-4- sauce -maison-.pdf');
  });

  testWidgets('sélectionner plusieurs recettes et exporter un recueil', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester);
    final service = FakePdfService();
    final presenter = FakePresenter();
    await open(tester, c, service, presenter);

    await tester.tap(find.byKey(const ValueKey('select-mode')));
    await tester.pump();
    expect(find.text('Choisis des recettes'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('export-selected'))).onPressed, isNull);

    await tester.tap(find.text('Poulet rôti au citron'));
    await tester.pump();
    expect(find.text('1 sélectionnée'), findsOneWidget);
    await tester.tap(find.text('Tarte aux pommes'));
    await tester.pump();
    expect(find.text('2 sélectionnées'), findsOneWidget);
    // En mode sélection, toucher une recette ne l'ouvre pas.
    expect(find.text('Ingrédients'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('export-selected')));
    await tester.pumpAndSettle();
    expect(service.calls.single.toSet(), {'Poulet rôti au citron', 'Tarte aux pommes'});
    expect(presenter.names, ['Carnet de recettes.pdf']);
  });

  testWidgets('tout sélectionner, puis quitter la sélection', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester);
    await open(tester, c, FakePdfService(), FakePresenter());
    await tester.tap(find.byKey(const ValueKey('select-mode')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('select-all')));
    await tester.pump();
    expect(find.text('2 sélectionnées'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('select-mode')));
    await tester.pump();
    expect(find.text('2 sélectionnées'), findsNothing);
    expect(find.byKey(const ValueKey('export-selected')), findsNothing);
  });

  testWidgets('échec de la création du PDF : message clair', (tester) async {
    bigScreen(tester);
    final c = await seeded(tester);
    final service = FakePdfService()..fail = true;
    final presenter = FakePresenter();
    await open(tester, c, service, presenter);
    await tester.tap(find.text('Poulet rôti au citron'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('export-pdf')));
    await tester.pumpAndSettle();
    expect(find.text('PDF impossible'), findsOneWidget);
    expect(presenter.names, isEmpty);
  });
}
