import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

/// Réduit une photo (côté le plus long : 1 400 px) et l'encode en JPEG (qualité 75),
/// comme la version Swift. Renvoie `null` si les données ne sont pas une image lisible.
Uint8List? resizeToJpeg(Uint8List bytes, {int maxSide = 1400, int quality = 75}) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  var image = img.bakeOrientation(decoded);
  final longest = math.max(image.width, image.height);
  if (longest > maxSide) {
    image = image.width >= image.height
        ? img.copyResize(image, width: maxSide)
        : img.copyResize(image, height: maxSide);
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: quality));
}

Uint8List? _resizeTask(Uint8List bytes) => resizeToJpeg(bytes);

/// Choix d'une photo par l'utilisateur. Isolé derrière une interface pour
/// pouvoir être remplacé dans les tests et sur chaque plateforme.
abstract class PhotoService {
  /// Photo choisie, déjà réduite et encodée en JPEG, ou `null` si annulé ou illisible.
  Future<Uint8List?> pickPhoto();
}

/// Sélection depuis la galerie (téléphone) ou un fichier (ordinateur, Web).
class ImagePickerPhotoService implements PhotoService {
  ImagePickerPhotoService();

  final ImagePicker _picker = ImagePicker();

  @override
  Future<Uint8List?> pickPhoto() async {
    final file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null) return null;
    final raw = await file.readAsBytes();
    return compute(_resizeTask, raw);
  }
}

/// Utilisé quand aucune sélection de photo n'est disponible.
class UnavailablePhotoService implements PhotoService {
  const UnavailablePhotoService();

  @override
  Future<Uint8List?> pickPhoto() async => null;
}
