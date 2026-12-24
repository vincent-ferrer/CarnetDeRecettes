import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import '../domain/models.dart';
import '../pdf/recipe_pdf.dart';

/// Fabrication d'un PDF à partir de recettes. Isolée pour pouvoir être remplacée
/// dans les tests (la vraie version charge les polices de l'application).
abstract class PdfService {
  Future<Uint8List> build({
    required List<Recipe> recipes,
    required List<String> categoryOrder,
    required PhotoLoader photoLoader,
  });
}

class AssetPdfService implements PdfService {
  AssetPdfService();

  Future<PdfFonts>? _fonts;

  @override
  Future<Uint8List> build({
    required List<Recipe> recipes,
    required List<String> categoryOrder,
    required PhotoLoader photoLoader,
  }) async {
    final fonts = await (_fonts ??= PdfFonts.loadFromBundle(rootBundle));
    return buildRecipesPdf(
      recipes: recipes,
      categoryOrder: categoryOrder,
      photoLoader: photoLoader,
      fonts: fonts,
    );
  }
}
