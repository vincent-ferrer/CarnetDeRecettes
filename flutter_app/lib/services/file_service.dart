import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Choix et enregistrement de fichiers de sauvegarde. Isolé pour pouvoir être
/// remplacé dans les tests et selon la plateforme.
abstract class FileService {
  /// Texte du fichier choisi, ou `null` si l'utilisateur annule.
  /// Lève une [FormatException] si le fichier n'est pas du texte UTF-8.
  Future<String?> pickBackupText();

  /// Propose d'enregistrer [text] sous [fileName]. `true` si c'est fait.
  Future<bool> saveBackup(String fileName, String text);

  /// Propose d'enregistrer des octets (par exemple un PDF). `true` si c'est fait.
  Future<bool> saveBytes(String fileName, Uint8List bytes);
}

class FilePickerFileService implements FileService {
  const FilePickerFileService();

  @override
  Future<String?> pickBackupText() async {
    final file = await FilePicker.pickFile();
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return utf8.decode(bytes);
  }

  @override
  Future<bool> saveBackup(String fileName, String text) =>
      saveBytes(fileName, Uint8List.fromList(utf8.encode(text)));

  @override
  Future<bool> saveBytes(String fileName, Uint8List bytes) async {
    final result = await FilePicker.saveFile(
      dialogTitle: 'Enregistrer le fichier',
      fileName: fileName,
      bytes: bytes,
    );
    return result != null;
  }
}

class UnavailableFileService implements FileService {
  const UnavailableFileService();

  @override
  Future<String?> pickBackupText() async => null;

  @override
  Future<bool> saveBackup(String fileName, String text) async => false;

  @override
  Future<bool> saveBytes(String fileName, Uint8List bytes) async => false;
}
