import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../domain/models.dart';
import '../domain/quantity.dart';
import '../domain/recipe_format.dart';
import '../domain/text_utils.dart';

/// Lecture de la photo d'une recette (octets JPEG), ou `null` si elle n'en a pas.
typedef PhotoLoader = Future<Uint8List?> Function(Recipe recipe);

/// Polices du PDF (IBM Plex Serif, licence SIL OFL) : elles couvrent les accents
/// français et les fractions ¼ ⅓ ½ ⅔ ¾, ce que les polices intégrées au PDF ne font pas.
class PdfFonts {
  PdfFonts({required this.regular, required this.bold, required this.italic, required this.boldItalic});

  factory PdfFonts.fromBytes({
    required ByteData regular,
    required ByteData bold,
    required ByteData italic,
    required ByteData boldItalic,
  }) {
    return PdfFonts(
      regular: pw.Font.ttf(regular),
      bold: pw.Font.ttf(bold),
      italic: pw.Font.ttf(italic),
      boldItalic: pw.Font.ttf(boldItalic),
    );
  }

  static Future<PdfFonts> loadFromBundle(AssetBundle bundle) async {
    Future<ByteData> load(String style) => bundle.load('assets/fonts/IBMPlexSerif-$style.ttf');
    return PdfFonts.fromBytes(
      regular: await load('Regular'),
      bold: await load('Bold'),
      italic: await load('Italic'),
      boldItalic: await load('BoldItalic'),
    );
  }

  final pw.Font regular;
  final pw.Font bold;
  final pw.Font italic;
  final pw.Font boldItalic;
}

/// Résultat détaillé de la fabrication d'un PDF (utile aux tests).
class RecipesPdf {
  RecipesPdf({required this.bytes, required this.startPages, required this.tocPages, required this.pageCount});

  final Uint8List bytes;

  /// Page de départ de chaque recette, mesurée dans le document final.
  final Map<String, int> startPages;

  /// Numéros de page écrits dans le sommaire et l'index (vide pour une seule recette).
  final Map<String, int> tocPages;

  final int pageCount;
}

/// Ordre du recueil : catégories dans l'ordre des réglages, puis ordre alphabétique.
List<Recipe> orderRecipes(List<Recipe> recipes, List<String> categoryOrder) {
  int rank(Recipe r) {
    final i = categoryOrder.indexOf(r.category);
    return i < 0 ? categoryOrder.length : i;
  }

  final list = recipes.toList();
  list.sort((a, b) {
    final ra = rank(a);
    final rb = rank(b);
    if (ra != rb) return ra.compareTo(rb);
    return compareText(a.title, b.title);
  });
  return list;
}

/// Une seule recette : PDF de cette recette seule. Plusieurs : recueil avec
/// couverture, sommaire, recettes et index (numéros de page exacts).
Future<Uint8List> buildRecipesPdf({
  required List<Recipe> recipes,
  required List<String> categoryOrder,
  required PhotoLoader photoLoader,
  required PdfFonts fonts,
  DateTime? now,
}) async {
  final result = await buildRecipesPdfDetailed(
    recipes: recipes,
    categoryOrder: categoryOrder,
    photoLoader: photoLoader,
    fonts: fonts,
    now: now,
  );
  return result.bytes;
}

Future<RecipesPdf> buildRecipesPdfDetailed({
  required List<Recipe> recipes,
  required List<String> categoryOrder,
  required PhotoLoader photoLoader,
  required PdfFonts fonts,
  DateTime? now,
}) async {
  if (recipes.isEmpty) throw ArgumentError('Aucune recette à exporter');
  final photos = <String, Uint8List>{};
  for (final r in recipes) {
    final bytes = await photoLoader(r);
    if (bytes != null) photos[r.id] = bytes;
  }
  final composer = _Composer(fonts: fonts, photos: photos, categoryOrder: categoryOrder, now: now ?? DateTime.now());
  if (recipes.length == 1) return composer.single(recipes.first);
  return composer.book(orderRecipes(recipes, categoryOrder));
}

// MARK: - Mise en page

final PdfColor _ink = PdfColor.fromInt(0xFF2B2A26);
final PdfColor _muted = PdfColor.fromInt(0xFF6B685F);
final PdfColor _sage = PdfColor.fromInt(0xFF5F7A5A);
final PdfColor _sageDark = PdfColor.fromInt(0xFF3F5A3B);
final PdfColor _line = PdfColor.fromInt(0xFFCFC8B6);
final PdfColor _panel = PdfColor.fromInt(0xFFF6F3EC);

/// Widget invisible qui note la page où il est dessiné (pour le sommaire et l'index).
class _PageMarker extends pw.Widget {
  _PageMarker(this.onPage);

  final void Function(int page) onPage;

  @override
  void layout(pw.Context context, pw.BoxConstraints constraints, {bool parentUsesSize = false}) {
    box = PdfRect.fromPoints(PdfPoint.zero, constraints.constrain(PdfPoint.zero));
  }

  @override
  void paint(pw.Context context) {
    super.paint(context);
    onPage(context.pageNumber);
  }
}

class _Composer {
  _Composer({required this.fonts, required this.photos, required this.categoryOrder, required this.now});

  final PdfFonts fonts;
  final Map<String, Uint8List> photos;
  final List<String> categoryOrder;
  final DateTime now;

  static const double _margin = 48;

  pw.TextStyle _style(
    double size, {
    PdfColor? color,
    bool bold = false,
    bool italic = false,
    double? letterSpacing,
    double? height,
  }) {
    return pw.TextStyle(
      fontSize: size,
      color: color ?? _ink,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      fontStyle: italic ? pw.FontStyle.italic : pw.FontStyle.normal,
      letterSpacing: letterSpacing,
      lineSpacing: height,
    );
  }

  pw.Document _document() => pw.Document(
        title: 'Carnet de recettes',
        theme: pw.ThemeData.withFont(
          base: fonts.regular,
          bold: fonts.bold,
          italic: fonts.italic,
          boldItalic: fonts.boldItalic,
        ),
      );

  // MARK: Une recette seule

  Future<RecipesPdf> single(Recipe r) async {
    final starts = <String, int>{};
    var last = 1;
    final doc = _document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(_margin, _margin, _margin, _margin),
        maxPages: 5000,
        build: (context) => [
          ..._recipeWidgets(r, (p) => starts[r.id] = p),
          _PageMarker((p) => last = p),
        ],
      ),
    );
    final bytes = await doc.save();
    return RecipesPdf(bytes: bytes, startPages: starts, tocPages: const {}, pageCount: last);
  }

  // MARK: Recueil (deux passes pour connaître les numéros de page)

  Future<RecipesPdf> book(List<Recipe> ordered) async {
    final first = await _book(ordered, const {});
    final second = await _book(ordered, first.startPages);
    return second;
  }

  Future<RecipesPdf> _book(List<Recipe> ordered, Map<String, int> pages) async {
    final starts = <String, int>{};
    var last = 1;
    final doc = _document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(_margin, _margin, _margin, 56),
        maxPages: 5000,
        footer: (context) {
          if (context.pageNumber == 1) return pw.SizedBox();
          return pw.Padding(
            padding: const pw.EdgeInsets.only(top: 10),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Carnet de recettes', style: _style(9, color: _muted)),
                pw.Text('${context.pageNumber}', style: _style(9, color: _muted)),
              ],
            ),
          );
        },
        build: (context) => [
          ..._cover(ordered.length),
          pw.NewPage(),
          ..._toc(ordered, pages),
          for (final r in ordered) ...[
            pw.NewPage(),
            ..._recipeWidgets(r, (p) => starts[r.id] = p),
          ],
          pw.NewPage(),
          ..._index(ordered, pages),
          _PageMarker((p) => last = p),
        ],
      ),
    );
    final bytes = await doc.save();
    return RecipesPdf(bytes: bytes, startPages: starts, tocPages: pages, pageCount: last);
  }

  // MARK: Couverture, sommaire, index

  pw.Widget _rule() => pw.Center(child: pw.Container(width: 64, height: 1, color: _sage));

  List<pw.Widget> _cover(int count) {
    return [
      pw.SizedBox(height: 230),
      pw.Center(
        child: pw.Text('Mon carnet de recettes', textAlign: pw.TextAlign.center, style: _style(40, bold: true)),
      ),
      pw.SizedBox(height: 16),
      _rule(),
      pw.SizedBox(height: 18),
      pw.Center(child: pw.Text(count > 1 ? '$count recettes' : '$count recette', style: _style(14, color: _muted))),
      pw.SizedBox(height: 6),
      pw.Center(child: pw.Text(formatDateFrLong(now), style: _style(12, color: _muted, italic: true))),
    ];
  }

  pw.Widget _sectionLabel(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 6, bottom: 8),
      child: pw.Text(text.toUpperCase(), style: _style(10.5, color: _sageDark, bold: true, letterSpacing: 2.5)),
    );
  }

  /// Ligne de sommaire ou d'index : titre, points de conduite, numéro de page.
  /// La ligne pointillée est dessinée derrière le texte, sur fond blanc.
  pw.Widget _entry(String title, int? page, {double indent = 0}) {
    return pw.Padding(
      padding: pw.EdgeInsets.only(left: indent, bottom: 7),
      child: pw.Stack(
        children: [
          pw.Positioned(
            left: 0,
            right: 0,
            bottom: 3,
            child: pw.Container(
              height: 1,
              decoration: pw.BoxDecoration(
                border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.8, style: pw.BorderStyle.dotted)),
              ),
            ),
          ),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Expanded(
                child: pw.Align(
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Container(
                    color: PdfColors.white,
                    padding: const pw.EdgeInsets.only(right: 4),
                    child: pw.Text(title, style: _style(12)),
                  ),
                ),
              ),
              pw.Container(
                width: 30,
                color: PdfColors.white,
                alignment: pw.Alignment.centerRight,
                child: pw.Text(page == null ? '–' : '$page', style: _style(12, color: _muted)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<pw.Widget> _toc(List<Recipe> ordered, Map<String, int> pages) {
    final names = <String>[...categoryOrder];
    for (final r in ordered) {
      if (!names.contains(r.category)) names.add(r.category);
    }
    final widgets = <pw.Widget>[
      pw.Text('Sommaire', style: _style(28, bold: true)),
      pw.SizedBox(height: 16),
    ];
    for (final name in names) {
      final items = ordered.where((r) => r.category == name).toList();
      if (items.isEmpty) continue;
      widgets.add(_sectionLabel(name.isEmpty ? 'Sans catégorie' : name));
      for (final r in items) {
        widgets.add(_entry(r.title, pages[r.id]));
      }
      widgets.add(pw.SizedBox(height: 10));
    }
    return widgets;
  }

  List<pw.Widget> _index(List<Recipe> ordered, Map<String, int> pages) {
    final alpha = ordered.toList()..sort((a, b) => compareText(a.title, b.title));
    final widgets = <pw.Widget>[
      pw.Text('Index', style: _style(28, bold: true)),
      pw.SizedBox(height: 16),
      _sectionLabel('Toutes les recettes (A–Z)'),
      for (final r in alpha) _entry(r.title, pages[r.id]),
    ];
    final tags = <String>{for (final r in ordered) ...r.tags}.toList()..sort(compareText);
    if (tags.isNotEmpty) {
      widgets
        ..add(pw.SizedBox(height: 16))
        ..add(_sectionLabel('Par étiquette'));
      for (final tag in tags) {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6, bottom: 6),
            child: pw.Text(tag, style: _style(12, color: _sageDark, bold: true, italic: true)),
          ),
        );
        for (final r in alpha.where((r) => r.tags.contains(tag))) {
          widgets.add(_entry(r.title, pages[r.id], indent: 14));
        }
      }
    }
    return widgets;
  }

  // MARK: Page(s) d'une recette

  pw.Widget _heading(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 8),
      child: pw.Text(text, style: _style(14, color: _sageDark, bold: true)),
    );
  }

  pw.Widget _ingredientRow(Ingredient ing) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.8, style: pw.BorderStyle.dotted)),
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(child: pw.Text(ing.name, style: _style(12))),
          pw.SizedBox(width: 8),
          pw.Text(ing.display(), style: _style(12, color: _muted)),
        ],
      ),
    );
  }

  pw.Widget _stepRow(int number, RecipeStep step) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 20,
            height: 20,
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(shape: pw.BoxShape.circle, border: pw.Border.all(color: _sage, width: 0.8)),
            child: pw.Text('$number', style: _style(10, color: _sageDark, bold: true)),
          ),
          pw.SizedBox(width: 10),
          pw.Expanded(child: pw.Text(step.text, style: _style(12, height: 3))),
        ],
      ),
    );
  }

  /// Deux colonnes (ingrédients à gauche, préparation à droite) quand le contenu
  /// tient raisonnablement sur une page ; sinon une seule colonne, qui peut
  /// se poursuivre sur plusieurs pages.
  bool _fitsTwoColumns(Recipe r, bool hasPhoto) {
    var steps = 28.0;
    for (final s in r.steps) {
      final lines = (s.text.length / 36).ceil();
      steps += (lines < 1 ? 1 : lines) * 16 + 10;
    }
    final ingredients = 28.0 + r.ingredients.length * 26;
    final limit = hasPhoto ? 300.0 : 440.0;
    return r.ingredients.length <= 12 && steps <= limit && ingredients <= limit;
  }

  List<pw.Widget> _recipeWidgets(Recipe r, void Function(int page) onStart) {
    final photo = photos[r.id];
    final hair = pw.BorderSide(color: _line, width: 0.6);
    final widgets = <pw.Widget>[
      _PageMarker(onStart),
      pw.Center(
        child: pw.Text(
          (r.category.isEmpty ? 'Sans catégorie' : r.category).toUpperCase(),
          style: _style(10, color: _sageDark, letterSpacing: 3),
        ),
      ),
      pw.SizedBox(height: 6),
      pw.Center(
        child: pw.Text(r.title, textAlign: pw.TextAlign.center, style: _style(photo == null ? 38 : 34, bold: true)),
      ),
      pw.SizedBox(height: 10),
      _rule(),
      pw.SizedBox(height: 14),
    ];

    if (photo != null) {
      widgets
        ..add(
          pw.Container(
            height: 160,
            width: double.infinity,
            decoration: pw.BoxDecoration(
              borderRadius: pw.BorderRadius.circular(6),
              image: pw.DecorationImage(image: pw.MemoryImage(photo), fit: pw.BoxFit.cover),
            ),
          ),
        )
        ..add(pw.SizedBox(height: 14));
    }

    pw.Widget metaItem(String value, String label) => pw.Expanded(
          child: pw.Column(
            children: [
              pw.Text(value, style: _style(15, bold: true)),
              pw.SizedBox(height: 2),
              pw.Text(label, style: _style(10, color: _muted)),
            ],
          ),
        );
    widgets.add(
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 8),
        decoration: pw.BoxDecoration(border: pw.Border(top: hair, bottom: hair)),
        child: pw.Row(
          children: [
            metaItem('${r.servings}', ServingUnit.label(r.servingsUnit, r.servings)),
            metaItem(durationText(r.prepMinutes), 'préparation'),
            metaItem(durationText(r.cookMinutes), 'cuisson'),
          ],
        ),
      ),
    );
    widgets.add(pw.SizedBox(height: 12));

    if (r.tags.isNotEmpty) {
      widgets
        ..add(pw.Center(child: pw.Text(r.tags.join('  ·  '), style: _style(10, color: _muted, italic: true))))
        ..add(pw.SizedBox(height: 12));
    }

    final ingredientWidgets = <pw.Widget>[
      _heading('Ingrédients'),
      for (final ing in r.ingredients) _ingredientRow(ing),
    ];
    final stepWidgets = <pw.Widget>[
      _heading('Préparation'),
      for (var i = 0; i < r.steps.length; i++) _stepRow(i + 1, r.steps[i]),
    ];

    if (_fitsTwoColumns(r, photo != null)) {
      widgets.add(
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(
              width: 190,
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: ingredientWidgets),
            ),
            pw.SizedBox(width: 28),
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: stepWidgets),
            ),
          ],
        ),
      );
    } else {
      widgets
        ..addAll(ingredientWidgets)
        ..add(pw.SizedBox(height: 14))
        ..addAll(stepWidgets);
    }

    final notes = r.notes.trim();
    if (notes.isNotEmpty) {
      widgets.add(pw.SizedBox(height: 10));
      final paragraphs = notes.split('\n').where((p) => p.trim().isNotEmpty).toList();
      for (var i = 0; i < paragraphs.length; i++) {
        widgets.add(
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.fromLTRB(14, 8, 12, 8),
            decoration: pw.BoxDecoration(
              color: _panel,
              border: pw.Border(left: pw.BorderSide(color: _sage, width: 3)),
            ),
            child: pw.RichText(
              text: pw.TextSpan(
                children: [
                  if (i == 0) pw.TextSpan(text: 'Notes — ', style: _style(11.5, color: _sageDark, bold: true, italic: true)),
                  pw.TextSpan(text: paragraphs[i].trim(), style: _style(11.5, italic: true, height: 3)),
                ],
              ),
            ),
          ),
        );
      }
    }
    return widgets;
  }
}
