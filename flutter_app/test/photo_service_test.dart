import 'dart:typed_data';

import 'package:carnet_de_recettes/services/photo_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

Uint8List png(int width, int height) =>
    Uint8List.fromList(img.encodePng(img.Image(width: width, height: height)));

void main() {
  test('une grande photo paysage est réduite à 1 400 px de large', () {
    final out = resizeToJpeg(png(2000, 1000))!;
    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, 1400);
    expect(decoded.height, 700);
  });

  test('une grande photo portrait est réduite à 1 400 px de haut', () {
    final out = resizeToJpeg(png(1000, 2000))!;
    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, 700);
    expect(decoded.height, 1400);
  });

  test('une petite photo garde sa taille et devient un JPEG', () {
    final out = resizeToJpeg(png(100, 50))!;
    expect(out[0], 0xFF);
    expect(out[1], 0xD8);
    final decoded = img.decodeJpg(out)!;
    expect(decoded.width, 100);
    expect(decoded.height, 50);
  });

  test('des données qui ne sont pas une image donnent null', () {
    expect(resizeToJpeg(Uint8List.fromList([1, 2, 3, 4])), isNull);
  });
}
