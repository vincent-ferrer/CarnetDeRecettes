import 'dart:typed_data';

/// Accès au stockage local : fichier de données principal et photos.
/// Plusieurs implémentations : fichiers (téléphone, ordinateur), mémoire (tests),
/// navigateur (jalon Web).
abstract class AppStorage {
  /// Contenu du fichier de données principal, ou `null` s'il n'existe pas encore.
  Future<String?> readLibrary();

  /// Version précédente du fichier de données (filet de sécurité), ou `null`.
  Future<String?> readLibraryBackup();

  /// Remplace le fichier de données en conservant l'ancienne version comme sauvegarde.
  Future<void> writeLibrary(String json);

  /// Réglages de l'application (apparence, taille du texte du mode cuisine), ou `null`.
  Future<String?> readSettings();
  Future<void> writeSettings(String json);

  Future<Uint8List?> readPhoto(String file);
  Future<void> writePhoto(String file, Uint8List bytes);
  Future<void> deletePhoto(String file);
  Future<List<String>> listPhotos();
}

/// Nom de photo accepté : lettres, chiffres, point, tiret et soulignement uniquement
/// (refuse tout chemin, par exemple « ../fichier »).
final RegExp _safePhotoName = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*$');

bool isSafePhotoName(String name) => _safePhotoName.hasMatch(name) && !name.contains('..');

void checkPhotoName(String name) {
  if (!isSafePhotoName(name)) {
    throw ArgumentError.value(name, 'file', 'Nom de photo invalide');
  }
}

/// Stockage en mémoire, pour les tests.
class MemoryStorage implements AppStorage {
  String? library;
  String? backup;
  final Map<String, Uint8List> photos = {};
  int libraryWrites = 0;
  String? settings;

  @override
  Future<String?> readSettings() async => settings;

  @override
  Future<void> writeSettings(String json) async {
    settings = json;
  }

  @override
  Future<String?> readLibrary() async => library;

  @override
  Future<String?> readLibraryBackup() async => backup;

  @override
  Future<void> writeLibrary(String json) async {
    if (library != null) backup = library;
    library = json;
    libraryWrites += 1;
  }

  @override
  Future<Uint8List?> readPhoto(String file) async {
    checkPhotoName(file);
    return photos[file];
  }

  @override
  Future<void> writePhoto(String file, Uint8List bytes) async {
    checkPhotoName(file);
    photos[file] = bytes;
  }

  @override
  Future<void> deletePhoto(String file) async {
    checkPhotoName(file);
    photos.remove(file);
  }

  @override
  Future<List<String>> listPhotos() async => photos.keys.toList();
}
