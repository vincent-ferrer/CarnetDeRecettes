import 'dart:io';
import 'dart:typed_data';

import 'storage.dart';

/// Stockage dans un dossier : `recettes.json` (+ `recettes.json.bak`) et `Photos/`.
/// Même organisation que la version Swift. Non disponible sur le Web.
class FileStorage implements AppStorage {
  FileStorage(this.root);

  final Directory root;

  String get _sep => Platform.pathSeparator;
  File get _library => File('${root.path}${_sep}recettes.json');
  File get _backup => File('${root.path}${_sep}recettes.json.bak');
  File get _temp => File('${root.path}${_sep}recettes.json.tmp');
  File get _settings => File('${root.path}${_sep}reglages.json');
  Directory get _photos => Directory('${root.path}${_sep}Photos');

  File _photo(String name) {
    checkPhotoName(name);
    return File('${_photos.path}$_sep$name');
  }

  @override
  Future<String?> readLibrary() async {
    final f = _library;
    if (!await f.exists()) return null;
    return f.readAsString();
  }

  @override
  Future<String?> readLibraryBackup() async {
    final f = _backup;
    if (!await f.exists()) return null;
    return f.readAsString();
  }

  /// Écriture sûre : le nouveau contenu est d'abord écrit dans un fichier
  /// temporaire, l'ancienne version est copiée en `.bak`, puis le fichier
  /// temporaire prend la place du fichier principal.
  @override
  Future<void> writeLibrary(String json) async {
    await root.create(recursive: true);
    await _temp.writeAsString(json, flush: true);
    if (await _library.exists()) {
      await _library.copy(_backup.path);
    }
    await _temp.rename(_library.path);
  }

  @override
  Future<String?> readSettings() async {
    final f = _settings;
    if (!await f.exists()) return null;
    return f.readAsString();
  }

  @override
  Future<void> writeSettings(String json) async {
    await root.create(recursive: true);
    await _settings.writeAsString(json, flush: true);
  }

  @override
  Future<Uint8List?> readPhoto(String file) async {
    final f = _photo(file);
    if (!await f.exists()) return null;
    return f.readAsBytes();
  }

  @override
  Future<void> writePhoto(String file, Uint8List bytes) async {
    final f = _photo(file);
    await _photos.create(recursive: true);
    await f.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<void> deletePhoto(String file) async {
    final f = _photo(file);
    if (await f.exists()) await f.delete();
  }

  @override
  Future<List<String>> listPhotos() async {
    final dir = _photos;
    if (!await dir.exists()) return <String>[];
    final names = <String>[];
    await for (final entity in dir.list()) {
      if (entity is File) names.add(entity.uri.pathSegments.last);
    }
    return names;
  }
}
