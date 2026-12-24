import 'dart:io';
import 'dart:typed_data';

import 'package:carnet_de_recettes/domain/models.dart';
import 'package:carnet_de_recettes/pdf/recipe_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'helpers.dart';

PdfFonts loadFonts() {
  ByteData read(String style) {
    final b = File('assets/fonts/IBMPlexSerif-$style.ttf').readAsBytesSync();
    return ByteData.view(b.buffer, b.offsetInBytes, b.lengthInBytes);
  }

  return PdfFonts.fromBytes(
    regular: read('Regular'),
    bold: read('Bold'),
    italic: read('Italic'),
    boldItalic: read('BoldItalic'),
  );
}

Future<Uint8List?> noPhotos(Recipe r) async => null;

Uint8List jpeg() => Uint8List.fromList(img.encodeJpg(img.Image(width: 400, height: 300), quality: 80));

Recipe longRecipe({String id = 'f0000000-0000-4000-8000-000000000009'}) => makeRecipe(
      id: id,
      title: 'Pot-au-feu des grands jours',
      category: 'Plat',
      ingredients: [
        for (var i = 0; i < 30; i++) Ingredient(id: 'li-$i', quantity: '${i + 1}', unit: 'g', name: 'Ingrédient numéro $i'),
      ],
      steps: [
        for (var i = 0; i < 40; i++)
          RecipeStep(id: 'ls-$i', text: 'Étape $i : ${'mélanger délicatement et laisser mijoter doucement ' * 8}'),
      ],
      notes: 'Première ligne.\n\nDeuxième ligne de notes.',
    );

void main() {
  final fonts = loadFonts();

  group('une seule recette', () {
    test('un PDF d\'une page, sans sommaire', () async {
      final r = makeRecipe();
      final result = await buildRecipesPdfDetailed(
        recipes: [r],
        categoryOrder: const ['Entrée', 'Plat', 'Dessert'],
        photoLoader: noPhotos,
        fonts: fonts,
      );
      expect(String.fromCharCodes(result.bytes.take(5)), '%PDF-');
      expect(result.pageCount, 1);
      expect(result.startPages[r.id], 1);
      expect(result.tocPages, isEmpty);
    });

    test('avec photo, notes et étiquettes', () async {
      final r = makeRecipe(notes: 'Piquer la peau.', photoFile: 'p.jpg');
      final bytes = jpeg();
      final result = await buildRecipesPdfDetailed(
        recipes: [r],
        categoryOrder: const ['Plat'],
        photoLoader: (recipe) async => bytes,
        fonts: fonts,
      );
      expect(result.pageCount, 1);
      expect(result.bytes.length, greaterThan(bytes.length ~/ 2));
    });

    test('une recette très longue se poursuit sur plusieurs pages', () async {
      final result = await buildRecipesPdfDetailed(
        recipes: [longRecipe()],
        categoryOrder: const ['Plat'],
        photoLoader: noPhotos,
        fonts: fonts,
      );
      expect(result.pageCount, greaterThanOrEqualTo(2));
    });

    test('accents, fractions et signes typographiques', () async {
      final r = makeRecipe(
        title: 'Œufs « mimosa » ⅓ ½ — 100 °C…',
        notes: 'Ça dépend d’un œuf, à ¾ cuit.',
        ingredients: const [Ingredient(id: 'a', quantity: '1/3', unit: 'l', name: 'Crème épaisse')],
      );
      final result = await buildRecipesPdfDetailed(
        recipes: [r],
        categoryOrder: const ['Plat'],
        photoLoader: noPhotos,
        fonts: fonts,
      );
      expect(result.pageCount, 1);
    });

    test('recette sans ingrédient ni étape', () async {
      final r = makeRecipe(ingredients: const [], steps: const [], tags: const []);
      final result = await buildRecipesPdfDetailed(
        recipes: [r],
        categoryOrder: const ['Plat'],
        photoLoader: noPhotos,
        fonts: fonts,
      );
      expect(result.pageCount, 1);
    });
  });

  group('recueil', () {
    final entree = makeRecipe(id: 'e0000000-0000-4000-8000-000000000001', title: 'Velouté', category: 'Entrée', tags: const ['Hiver']);
    final boeuf = makeRecipe(id: 'b0000000-0000-4000-8000-000000000002', title: 'Bœuf bourguignon', category: 'Plat', tags: const ['Hiver', 'Mijoté']);
    final poulet = makeRecipe(id: 'a0000000-0000-4000-8000-000000000003', title: 'Poulet rôti', category: 'Plat');
    final dessert = makeRecipe(id: 'd0000000-0000-4000-8000-000000000004', title: 'Tarte aux pommes', category: 'Dessert', tags: const ['Goûter']);

    test('ordre : catégories des réglages, puis ordre alphabétique', () {
      final ordered = orderRecipes([dessert, poulet, entree, boeuf], const ['Entrée', 'Apéritif', 'Plat', 'Dessert']);
      expect(ordered.map((r) => r.title), ['Velouté', 'Bœuf bourguignon', 'Poulet rôti', 'Tarte aux pommes']);
    });

    test('numéros de page du sommaire = pages réelles', () async {
      final result = await buildRecipesPdfDetailed(
        recipes: [dessert, poulet, longRecipe(), entree, boeuf],
        categoryOrder: const ['Entrée', 'Apéritif', 'Plat', 'Dessert'],
        photoLoader: noPhotos,
        fonts: fonts,
        now: DateTime(2026, 12, 24),
      );
      expect(result.startPages.keys.toSet(), {entree.id, boeuf.id, poulet.id, dessert.id, 'f0000000-0000-4000-8000-000000000009'});
      // Ce qui est écrit dans le sommaire et l'index correspond au document final.
      expect(result.tocPages, result.startPages);
      // Couverture (1) et sommaire (au moins 1) avant la première recette.
      final starts = result.startPages;
      expect(starts[entree.id], greaterThanOrEqualTo(3));
      expect(starts[entree.id]!, lessThan(starts[boeuf.id]!));
      expect(starts[boeuf.id]!, lessThan(starts['f0000000-0000-4000-8000-000000000009']!));
      expect(starts[poulet.id]!, lessThan(starts[dessert.id]!));
      // L'index est après la dernière recette.
      expect(result.pageCount, greaterThan(starts[dessert.id]!));
      expect(String.fromCharCodes(result.bytes.take(5)), '%PDF-');
    });

    test('recueil avec photos', () async {
      final bytes = jpeg();
      final result = await buildRecipesPdfDetailed(
        recipes: [entree, poulet],
        categoryOrder: const ['Entrée', 'Plat'],
        photoLoader: (r) async => r.id == poulet.id ? bytes : null,
        fonts: fonts,
      );
      expect(result.startPages, hasLength(2));
    });

    test('une photo est lue une seule fois par recette', () async {
      final seen = <String>[];
      await buildRecipesPdfDetailed(
        recipes: [entree, poulet],
        categoryOrder: const ['Entrée', 'Plat'],
        photoLoader: (r) async {
          seen.add(r.id);
          return null;
        },
        fonts: fonts,
      );
      expect(seen, [entree.id, poulet.id]);
    });
  });

  test('aucune recette : erreur claire', () async {
    await expectLater(
      buildRecipesPdf(recipes: const [], categoryOrder: const [], photoLoader: noPhotos, fonts: fonts),
      throwsArgumentError,
    );
  });
}
