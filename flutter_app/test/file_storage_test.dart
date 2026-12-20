import 'dart:io';
import 'dart:typed_data';

import 'package:carnet_de_recettes/storage/file_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('carnet_test_');
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  test('bibliothèque : écriture, relecture et sauvegarde de la version précédente', () async {
    final s = FileStorage(dir);
    expect(await s.readLibrary(), isNull);
    expect(await s.readLibraryBackup(), isNull);
    await s.writeLibrary('{"a":"Mélanger à 200 °C"}');
    expect(await s.readLibrary(), '{"a":"Mélanger à 200 °C"}');
    expect(await s.readLibraryBackup(), isNull);
    await s.writeLibrary('{"a":2}');
    expect(await s.readLibrary(), '{"a":2}');
    expect(await s.readLibraryBackup(), '{"a":"Mélanger à 200 °C"}');
    expect(File('${dir.path}${Platform.pathSeparator}recettes.json.tmp').existsSync(), isFalse);
  });

  test('photos : écriture, lecture, liste, suppression', () async {
    final s = FileStorage(dir);
    expect(await s.listPhotos(), isEmpty);
    await s.writePhoto('a.jpg', Uint8List.fromList([1, 2, 3]));
    await s.writePhoto('b.jpg', Uint8List.fromList([4]));
    expect(await s.readPhoto('a.jpg'), [1, 2, 3]);
    expect(await s.readPhoto('absente.jpg'), isNull);
    final names = await s.listPhotos();
    expect(names..sort(), ['a.jpg', 'b.jpg']);
    await s.deletePhoto('a.jpg');
    await s.deletePhoto('a.jpg'); // supprimer deux fois ne pose pas de problème
    expect(await s.listPhotos(), ['b.jpg']);
  });

  test('noms de photo dangereux refusés', () async {
    final s = FileStorage(dir);
    expect(() => s.readPhoto('../recettes.json'), throwsArgumentError);
    expect(() => s.writePhoto('a/b.jpg', Uint8List(1)), throwsArgumentError);
    expect(() => s.deletePhoto(r'..\x.jpg'), throwsArgumentError);
    expect(() => s.readPhoto(''), throwsArgumentError);
  });
}
