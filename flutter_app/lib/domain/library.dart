import 'dart:convert';

import 'models.dart';
import 'recipe_format.dart';
import 'text_utils.dart';
import 'uuid.dart';

enum ConflictChoice { keepApp, takeFile }

enum DuplicateChoice { keepBoth, replaceWithFile, ignoreFile }

/// Même identifiant, contenu différent.
class ImportConflict {
  const ImportConflict({required this.local, required this.incoming, required this.differences});

  final Recipe local;
  final Recipe incoming;
  final List<String> differences;

  String get id => incoming.id;
}

/// Même titre, identifiant différent.
class PossibleDuplicate {
  const PossibleDuplicate({required this.local, required this.incoming});

  final Recipe local;
  final Recipe incoming;

  String get id => incoming.id;
}

class ImportAnalysis {
  ImportAnalysis(this.backup);

  final BackupFile backup;
  final List<Recipe> added = [];
  int identicalCount = 0;
  final List<ImportConflict> conflicts = [];
  final List<PossibleDuplicate> possibleDuplicates = [];
}

class ImportSummary {
  ImportSummary({
    required this.added,
    required this.updated,
    required this.ignored,
    required this.importedRecipes,
  });

  final int added;
  final int updated;
  final int ignored;

  /// Recettes ajoutées ou remplacées : leurs photos (dans `backup.photos`)
  /// doivent être écrites sur le disque par l'appelant.
  final List<Recipe> importedRecipes;

  String get message => '$added recette(s) ajoutée(s), $updated mise(s) à jour, $ignored ignorée(s).';
}

/// Données de l'application : catégories, unités de portions, recettes.
/// Logique pure, sans accès au disque (la persistance est branchée à part).
class Library {
  Library({List<String>? categories, List<String>? servingUnits, List<Recipe>? recipes})
      : categories = categories ?? ['Entrée', 'Apéritif', 'Plat', 'Dessert'],
        servingUnits = servingUnits ?? List<String>.of(ServingUnit.defaults),
        recipes = recipes ?? [];

  /// Lecture tolérante du fichier de données principal.
  factory Library.decode(String text) {
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Données illisibles.');
    }
    final cats = decoded['categories'];
    final units = decoded['servingUnits'];
    final recs = decoded['recipes'];
    final categories = cats is List ? cats.whereType<String>().toList() : <String>[];
    final servingUnits = units is List ? units.whereType<String>().toList() : <String>[];
    return Library(
      categories: categories.isEmpty ? null : categories,
      servingUnits: servingUnits.isEmpty ? null : servingUnits,
      recipes: recs is List
          ? recs.whereType<Map<String, dynamic>>().map(Recipe.fromJson).toList()
          : <Recipe>[],
    );
  }

  List<String> categories;
  List<String> servingUnits;
  List<Recipe> recipes;

  String encode() => jsonEncode({
        'categories': categories,
        'recipes': recipes.map((r) => r.toJson()).toList(),
        'servingUnits': servingUnits,
      });

  // MARK: Recettes

  /// Ajoute ou met à jour une recette (date de modification actualisée).
  void upsert(Recipe recipe, {DateTime? now}) {
    final r = recipe.copyWith(modifiedAt: now ?? nowTruncated());
    ensureCategory(r.category);
    ensureServingUnit(r.servingsUnit);
    final i = recipes.indexWhere((x) => x.id == r.id);
    if (i >= 0) {
      recipes[i] = r;
    } else {
      recipes.add(r);
    }
  }

  void delete(String id) => recipes.removeWhere((r) => r.id == id);

  void toggleFavorite(String id) {
    final i = recipes.indexWhere((r) => r.id == id);
    if (i < 0) return;
    recipes[i] = recipes[i].copyWith(isFavorite: !recipes[i].isFavorite);
  }

  /// Copie d'une recette : nouvel identifiant (recette, ingrédients, étapes),
  /// titre « … (copie) », non favorite. La photo est à copier par l'appelant.
  Recipe duplicate(String id) {
    final source = recipes.firstWhere((r) => r.id == id);
    final copy = source.copyWith(
      id: newUuid(),
      title: '${source.title} (copie)',
      isFavorite: false,
      ingredients: source.ingredients.map((i) => i.copyWith(id: newUuid())).toList(),
      steps: source.steps.map((s) => s.copyWith(id: newUuid())).toList(),
    );
    upsert(copy);
    return copy;
  }

  // MARK: Catégories

  List<String> get allTags {
    final set = <String>{for (final r in recipes) ...r.tags};
    final list = set.toList()..sort(compareText);
    return list;
  }

  void ensureCategory(String name) {
    final n = name.trim();
    if (n.isEmpty || categories.contains(n)) return;
    categories.add(n);
  }

  void addCategory(String name) {
    final n = name.trim();
    if (n.isEmpty || categories.any((c) => folded(c) == folded(n))) return;
    categories.add(n);
  }

  void renameCategory(String old, String to) {
    final n = to.trim();
    final i = categories.indexOf(old);
    if (n.isEmpty || i < 0) return;
    if (n != old && categories.any((c) => folded(c) == folded(n))) return;
    categories[i] = n;
    for (var k = 0; k < recipes.length; k++) {
      if (recipes[k].category == old) recipes[k] = recipes[k].copyWith(category: n);
    }
  }

  /// Déplace une catégorie : [newIndex] est la position finale après retrait.
  void moveCategory(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= categories.length) return;
    final target = newIndex < 0 ? 0 : (newIndex >= categories.length ? categories.length - 1 : newIndex);
    final item = categories.removeAt(oldIndex);
    categories.insert(target, item);
  }

  void deleteCategory(String name, {required String moveTo}) {
    if (categories.length <= 1 || name == moveTo || !categories.contains(moveTo)) return;
    for (var k = 0; k < recipes.length; k++) {
      if (recipes[k].category == name) recipes[k] = recipes[k].copyWith(category: moveTo);
    }
    categories.removeWhere((c) => c == name);
  }

  // MARK: Unités de portions

  void ensureServingUnit(String name) {
    final n = name.trim();
    if (n.isEmpty || servingUnits.any((u) => folded(u) == folded(n))) return;
    servingUnits.add(n);
  }

  void renameServingUnit(String old, String to) {
    final n = to.trim();
    final i = servingUnits.indexOf(old);
    if (n.isEmpty || i < 0) return;
    if (n != old && servingUnits.any((u) => folded(u) == folded(n))) return;
    servingUnits[i] = n;
    for (var k = 0; k < recipes.length; k++) {
      if (recipes[k].servingsUnit == old) recipes[k] = recipes[k].copyWith(servingsUnit: n);
    }
  }

  void deleteServingUnit(String name, {required String moveTo}) {
    if (servingUnits.length <= 1 || name == moveTo || !servingUnits.contains(moveTo)) return;
    for (var k = 0; k < recipes.length; k++) {
      if (recipes[k].servingsUnit == name) recipes[k] = recipes[k].copyWith(servingsUnit: moveTo);
    }
    servingUnits.removeWhere((u) => u == name);
  }

  // MARK: Étiquettes

  void renameTag(String old, String to) {
    final n = to.trim();
    if (n.isEmpty) return;
    for (var k = 0; k < recipes.length; k++) {
      if (!recipes[k].tags.contains(old)) continue;
      final seen = <String>{};
      final tags = recipes[k].tags.map((t) => t == old ? n : t).where(seen.add).toList();
      recipes[k] = recipes[k].copyWith(tags: tags);
    }
  }

  void deleteTag(String tag) {
    for (var k = 0; k < recipes.length; k++) {
      if (recipes[k].tags.contains(tag)) {
        recipes[k] = recipes[k].copyWith(tags: recipes[k].tags.where((t) => t != tag).toList());
      }
    }
  }

  // MARK: Import d'une sauvegarde

  /// Compare une sauvegarde aux données locales : nouvelles recettes, recettes
  /// identiques, conflits (même identifiant) et doublons possibles (même titre).
  ImportAnalysis analyze(BackupFile backup) {
    final result = ImportAnalysis(backup);
    for (final incoming in backup.recipes) {
      final localIndex = recipes.indexWhere((r) => r.id == incoming.id);
      if (localIndex >= 0) {
        final local = recipes[localIndex];
        final diffs = differences(local, incoming);
        if (diffs.isEmpty) {
          result.identicalCount += 1;
        } else {
          result.conflicts.add(ImportConflict(local: local, incoming: incoming, differences: diffs));
        }
      } else {
        final dupIndex = recipes.indexWhere((r) => folded(r.title) == folded(incoming.title));
        if (dupIndex >= 0) {
          result.possibleDuplicates.add(PossibleDuplicate(local: recipes[dupIndex], incoming: incoming));
        } else {
          result.added.add(incoming);
        }
      }
    }
    return result;
  }

  /// Champs qui diffèrent entre deux versions d'une recette (la date de
  /// modification et le contenu de la photo ne comptent pas, seulement sa présence).
  static List<String> differences(Recipe a, Recipe b) {
    final d = <String>[];
    if (a.title != b.title) d.add('titre');
    if (a.category != b.category) d.add('catégorie');
    if (!_sameList(a.tags, b.tags)) d.add('étiquettes');
    if (a.servings != b.servings || a.servingsUnit != b.servingsUnit) d.add('portions');
    if (a.prepMinutes != b.prepMinutes || a.cookMinutes != b.cookMinutes) d.add('temps');
    final ia = a.ingredients.map((i) => '${i.quantity}|${i.unit}|${i.name}').toList();
    final ib = b.ingredients.map((i) => '${i.quantity}|${i.unit}|${i.name}').toList();
    if (!_sameList(ia, ib)) d.add('ingrédients');
    final sa = a.steps.map((s) => '${s.text}|${s.timerMinutes ?? -1}').toList();
    final sb = b.steps.map((s) => '${s.text}|${s.timerMinutes ?? -1}').toList();
    if (!_sameList(sa, sb)) d.add('étapes');
    if (a.notes != b.notes) d.add('notes');
    if ((a.photoFile == null) != (b.photoFile == null)) d.add('photo');
    return d;
  }

  static bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Applique l'import selon les choix de l'utilisateur. Sans choix pour un
  /// conflit, la version locale est conservée ; sans choix pour un doublon
  /// possible, le fichier est ignoré.
  ImportSummary apply(
    ImportAnalysis analysis, {
    Map<String, ConflictChoice> conflictChoices = const {},
    Map<String, DuplicateChoice> duplicateChoices = const {},
  }) {
    var added = 0;
    var updated = 0;
    var ignored = analysis.identicalCount;
    final imported = <Recipe>[];

    for (final r in analysis.added) {
      ensureCategory(r.category);
      recipes.add(r);
      imported.add(r);
      added += 1;
    }
    for (final c in analysis.conflicts) {
      final i = recipes.indexWhere((r) => r.id == c.local.id);
      if (conflictChoices[c.id] == ConflictChoice.takeFile && i >= 0) {
        ensureCategory(c.incoming.category);
        recipes[i] = c.incoming;
        imported.add(c.incoming);
        updated += 1;
      } else {
        ignored += 1;
      }
    }
    for (final d in analysis.possibleDuplicates) {
      final choice = duplicateChoices[d.id] ?? DuplicateChoice.ignoreFile;
      switch (choice) {
        case DuplicateChoice.keepBoth:
          ensureCategory(d.incoming.category);
          recipes.add(d.incoming);
          imported.add(d.incoming);
          added += 1;
        case DuplicateChoice.replaceWithFile:
          ensureCategory(d.incoming.category);
          recipes.removeWhere((r) => r.id == d.local.id);
          recipes.add(d.incoming);
          imported.add(d.incoming);
          updated += 1;
        case DuplicateChoice.ignoreFile:
          ignored += 1;
      }
    }
    for (final u in analysis.backup.servingUnits) {
      ensureServingUnit(u);
    }
    for (final r in List<Recipe>.of(recipes)) {
      ensureServingUnit(r.servingsUnit);
    }
    return ImportSummary(added: added, updated: updated, ignored: ignored, importedRecipes: imported);
  }

  /// Sauvegarde complète (les photos sont fournies par l'appelant, déjà en base64).
  BackupFile toBackup({Map<String, String> photos = const {}, DateTime? now}) => BackupFile(
        version: 1,
        exportedAt: now,
        categories: List<String>.of(categories),
        servingUnits: List<String>.of(servingUnits),
        recipes: List<Recipe>.of(recipes),
        photos: photos,
      );
}
