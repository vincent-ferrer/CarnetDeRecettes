import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../domain/library.dart';
import '../domain/models.dart';
import '../domain/settings.dart';
import '../domain/uuid.dart';
import '../storage/storage.dart';

enum PhotoAction { keep, remove, set }

/// Ce qu'il faut faire de la photo d'une recette lors de l'enregistrement.
class PhotoChange {
  const PhotoChange._(this.action, this.bytes);

  const PhotoChange.keep() : this._(PhotoAction.keep, null);
  const PhotoChange.remove() : this._(PhotoAction.remove, null);
  PhotoChange.set(Uint8List photoBytes) : this._(PhotoAction.set, photoBytes);

  final PhotoAction action;
  final Uint8List? bytes;
}

/// État de l'application : données (catégories, unités, recettes), enregistrement
/// automatique, photos, sauvegarde et import. Aucune dépendance à l'interface.
class AppController extends ChangeNotifier {
  AppController(this.storage);

  final AppStorage storage;
  Library library = Library();
  AppSettings settings = const AppSettings();

  bool loaded = false;

  /// `true` si le fichier principal était illisible et que la version
  /// précédente (sauvegarde automatique) a été utilisée.
  bool recoveredFromBackup = false;

  /// Message si les données sont illisibles et sans sauvegarde : dans ce cas
  /// aucune écriture n'est faite, pour ne pas écraser le fichier d'origine.
  String? loadProblem;

  bool get writesBlocked => loadProblem != null;

  /// Charge les données. Un fichier absent donne une bibliothèque vide (premier
  /// lancement). Un fichier illisible est remplacé par sa sauvegarde si elle existe.
  Future<void> load() async {
    recoveredFromBackup = false;
    loadProblem = null;
    String? text;
    try {
      text = await storage.readLibrary();
    } on Exception catch (e) {
      loadProblem = 'Lecture impossible : $e';
    }
    Library? lib;
    if (text != null) {
      try {
        lib = Library.decode(text);
      } on FormatException {
        lib = null;
      }
      if (lib == null) {
        String? backupText;
        try {
          backupText = await storage.readLibraryBackup();
        } on Exception {
          backupText = null;
        }
        if (backupText != null) {
          try {
            lib = Library.decode(backupText);
            recoveredFromBackup = true;
          } on FormatException {
            lib = null;
          }
        }
        if (lib == null) {
          loadProblem = 'Le fichier de données est illisible et aucune sauvegarde n\'est utilisable.';
        }
      }
    }
    library = lib ?? Library();
    settings = await _loadSettings();
    loaded = true;
    notifyListeners();
  }

  Future<AppSettings> _loadSettings() async {
    try {
      final text = await storage.readSettings();
      if (text == null) return const AppSettings();
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return AppSettings.fromJson(decoded);
    } on FormatException {
      // Réglages illisibles : valeurs par défaut.
    } on Exception {
      // Lecture impossible : valeurs par défaut.
    }
    return const AppSettings();
  }

  /// Enregistre les réglages (fichier séparé, jamais bloqué par un problème de données).
  Future<void> updateSettings(AppSettings s) async {
    settings = s;
    notifyListeners();
    await storage.writeSettings(jsonEncode(s.toJson()));
  }

  /// Après confirmation explicite de l'utilisateur : repart d'une bibliothèque
  /// vide et réautorise les écritures (le fichier illisible sera remplacé).
  void startFresh() {
    library = Library();
    loadProblem = null;
    notifyListeners();
  }

  void _ensureWritable() {
    if (writesBlocked) {
      throw StateError('Écriture bloquée : les données existantes sont illisibles.');
    }
  }

  Future<void> save() async {
    _ensureWritable();
    await storage.writeLibrary(library.encode());
  }

  Future<void> _commit() async {
    await save();
    notifyListeners();
  }

  // MARK: Photos

  Future<String> _storePhoto(Uint8List bytes) async {
    final name = '${newUuid()}.jpg';
    await storage.writePhoto(name, bytes);
    return name;
  }

  bool _photoStillUsed(String file) => library.recipes.any((r) => r.photoFile == file);

  Future<void> _removePhotoIfUnused(String? file) async {
    if (file == null || _photoStillUsed(file)) return;
    await storage.deletePhoto(file);
  }

  Future<Uint8List?> photoBytes(Recipe r) async {
    final f = r.photoFile;
    if (f == null) return null;
    return storage.readPhoto(f);
  }

  /// Supprime les photos que plus aucune recette n'utilise.
  Future<void> cleanupOrphanPhotos() async {
    final used = <String>{
      for (final r in library.recipes)
        if (r.photoFile != null) r.photoFile!,
    };
    for (final f in await storage.listPhotos()) {
      if (!used.contains(f)) await storage.deletePhoto(f);
    }
  }

  // MARK: Recettes

  Recipe? recipeById(String id) {
    for (final r in library.recipes) {
      if (r.id == id) return r;
    }
    return null;
  }

  Future<void> upsert(Recipe recipe, {PhotoChange photo = const PhotoChange.keep()}) async {
    _ensureWritable();
    final oldFile = recipeById(recipe.id)?.photoFile;
    var r = recipe;
    switch (photo.action) {
      case PhotoAction.keep:
        break;
      case PhotoAction.remove:
        r = r.copyWith(clearPhotoFile: true);
      case PhotoAction.set:
        final name = await _storePhoto(photo.bytes!);
        r = r.copyWith(photoFile: name);
    }
    library.upsert(r);
    await _removePhotoIfUnused(oldFile);
    await _commit();
  }

  Future<void> delete(String id) async {
    _ensureWritable();
    final old = recipeById(id)?.photoFile;
    library.delete(id);
    await _removePhotoIfUnused(old);
    await _commit();
  }

  Future<void> toggleFavorite(String id) async {
    _ensureWritable();
    library.toggleFavorite(id);
    await _commit();
  }

  /// Duplique une recette, y compris sa photo (nouveau fichier).
  Future<Recipe> duplicate(String id) async {
    _ensureWritable();
    final source = recipeById(id);
    if (source == null) throw ArgumentError.value(id, 'id', 'Recette introuvable');
    final bytes = source.photoFile == null ? null : await storage.readPhoto(source.photoFile!);
    final copy = library.duplicate(id);
    final newName = bytes == null ? null : await _storePhoto(bytes);
    final i = library.recipes.indexWhere((r) => r.id == copy.id);
    library.recipes[i] = newName == null
        ? library.recipes[i].copyWith(clearPhotoFile: true)
        : library.recipes[i].copyWith(photoFile: newName);
    await _commit();
    return library.recipes[i];
  }

  // MARK: Catégories, unités, étiquettes

  Future<void> addCategory(String name) => _change(() => library.addCategory(name));

  Future<void> renameCategory(String old, String to) => _change(() => library.renameCategory(old, to));

  Future<void> moveCategory(int oldIndex, int newIndex) => _change(() => library.moveCategory(oldIndex, newIndex));

  Future<void> deleteCategory(String name, {required String moveTo}) =>
      _change(() => library.deleteCategory(name, moveTo: moveTo));

  Future<void> addServingUnit(String name) => _change(() => library.ensureServingUnit(name));

  Future<void> renameServingUnit(String old, String to) =>
      _change(() => library.renameServingUnit(old, to));

  Future<void> deleteServingUnit(String name, {required String moveTo}) =>
      _change(() => library.deleteServingUnit(name, moveTo: moveTo));

  Future<void> renameTag(String old, String to) => _change(() => library.renameTag(old, to));

  Future<void> deleteTag(String tag) => _change(() => library.deleteTag(tag));

  Future<void> _change(void Function() action) async {
    _ensureWritable();
    action();
    await _commit();
  }

  // MARK: Sauvegarde et import

  /// Texte JSON de la sauvegarde complète (recettes, catégories, unités, photos en base64).
  Future<String> exportBackup() async {
    final photos = <String, String>{};
    for (final r in library.recipes) {
      final f = r.photoFile;
      if (f == null || photos.containsKey(f)) continue;
      final bytes = await storage.readPhoto(f);
      if (bytes != null) photos[f] = base64Encode(bytes);
    }
    return library.toBackup(photos: photos).encode();
  }

  /// Analyse un fichier de sauvegarde sans rien modifier.
  /// Lève une [FormatException] si le fichier n'est pas une sauvegarde.
  ImportAnalysis analyzeBackup(String text) => library.analyze(BackupFile.decode(text));

  Future<ImportSummary> applyImport(
    ImportAnalysis analysis, {
    Map<String, ConflictChoice> conflictChoices = const {},
    Map<String, DuplicateChoice> duplicateChoices = const {},
  }) async {
    _ensureWritable();
    final summary = library.apply(
      analysis,
      conflictChoices: conflictChoices,
      duplicateChoices: duplicateChoices,
    );
    for (final r in summary.importedRecipes) {
      final file = r.photoFile;
      if (file == null || !isSafePhotoName(file)) continue;
      final encoded = analysis.backup.photos[file];
      if (encoded == null) continue;
      try {
        await storage.writePhoto(file, base64Decode(encoded));
      } on FormatException {
        // Photo illisible dans le fichier : la recette est importée sans elle.
      }
    }
    // Un fichier d'import ne doit jamais pouvoir désigner un chemin : toute photo
    // dont le nom est suspect est retirée de la recette importée.
    for (var i = 0; i < library.recipes.length; i++) {
      final f = library.recipes[i].photoFile;
      if (f != null && !isSafePhotoName(f)) {
        library.recipes[i] = library.recipes[i].copyWith(clearPhotoFile: true);
      }
    }
    await cleanupOrphanPhotos();
    await _commit();
    return summary;
  }
}
