import 'package:carnet_de_recettes/domain/models.dart';
import 'package:carnet_de_recettes/domain/quantity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Quantity.parse', () {
    test('nombres et fractions', () {
      expect(Quantity.parse('2'), 2.0);
      expect(Quantity.parse('1,5'), 1.5);
      expect(Quantity.parse('1/2'), 0.5);
      expect(Quantity.parse(' 3 '), 3.0);
    });
    test('texte libre et cas invalides', () {
      expect(Quantity.parse('au goût'), isNull);
      expect(Quantity.parse(''), isNull);
      expect(Quantity.parse('1/0'), isNull);
      // Comme dans la version Swift, « 1 1/2 » n'est pas reconnu.
      expect(Quantity.parse('1 1/2'), isNull);
    });
  });

  group('Quantity.format', () {
    test('entiers au-delà de 10', () {
      expect(Quantity.format(12.4), '12');
      expect(Quantity.format(500), '500');
      expect(Quantity.format(9.99), '10');
    });
    test('fractions courantes', () {
      expect(Quantity.format(0.5), '½');
      expect(Quantity.format(1.5), '1 ½');
      expect(Quantity.format(2.25), '2 ¼');
      expect(Quantity.format(1 / 3), '⅓');
      expect(Quantity.format(3.0), '3');
      expect(Quantity.format(1.97), '2');
      expect(Quantity.format(0.97), '1');
    });
    test('décimales avec virgule', () {
      expect(Quantity.format(0.1), '0,1');
      expect(Quantity.format(3.6), '3,6');
    });
  });

  group('Quantity.scaled', () {
    test('facteur 1 : texte inchangé', () {
      expect(Quantity.scaled('1/2', 1), '1/2');
      expect(Quantity.scaled('au goût', 3), 'au goût');
    });
    test('facteur différent de 1', () {
      expect(Quantity.scaled('2', 1.5), '3');
      expect(Quantity.scaled('1/2', 3), '1 ½');
    });
  });

  group('Ingredient.display', () {
    test('quantité et unité', () {
      const farine = Ingredient(id: 'x', quantity: '250', unit: 'g', name: 'Farine');
      expect(farine.display(), '250 g');
      expect(farine.display(factor: 2), '500 g');
    });
    test('sans quantité', () {
      const pincee = Ingredient(id: 'x', quantity: '', unit: 'pincée', name: 'Sel');
      expect(pincee.display(), 'pincée');
      const libre = Ingredient(id: 'x', quantity: 'au goût', unit: '', name: 'Poivre');
      expect(libre.display(factor: 2), 'au goût');
    });
  });
}
