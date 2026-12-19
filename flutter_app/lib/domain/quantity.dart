import 'models.dart';

/// Lecture, mise à l'échelle et affichage des quantités (port du code Swift).
class Quantity {
  static final RegExp _numeric = RegExp(r'^[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?$');

  static double? _plain(String t) {
    if (!_numeric.hasMatch(t)) return null;
    final v = double.tryParse(t);
    return (v != null && v.isFinite) ? v : null;
  }

  /// Nombre décimal (virgule acceptée) ou fraction « a/b ». Sinon `null`
  /// (texte libre comme « au goût »).
  static double? parse(String s) {
    final t = s.trim().replaceAll(',', '.');
    if (t.isEmpty) return null;
    final direct = _plain(t);
    if (direct != null) return direct;
    final parts = t.split('/').where((p) => p.isNotEmpty).toList();
    if (parts.length == 2) {
      final a = _plain(parts[0].trim());
      final b = _plain(parts[1].trim());
      if (a != null && b != null && b != 0) return a / b;
    }
    return null;
  }

  static String scaled(String s, double factor) {
    if ((factor - 1).abs() < 0.0001) return s;
    final v = parse(s);
    if (v == null) return s;
    return format(v * factor);
  }

  static const List<double> _fractions = [0, 0.25, 1 / 3, 0.5, 2 / 3, 0.75, 1];
  static const List<String> _symbols = ['', '¼', '⅓', '½', '⅔', '¾', ''];

  /// Affichage lisible : entier au-delà de 10, fractions courantes en dessous.
  static String format(double v) {
    if (v >= 10) return v.round().toString();
    final whole = v.floor();
    final frac = v - whole;
    var best = 0;
    for (var i = 0; i < _fractions.length; i++) {
      if ((frac - _fractions[i]).abs() < (frac - _fractions[best]).abs()) {
        best = i;
      }
    }
    if ((frac - _fractions[best]).abs() < 0.05) {
      final w = _fractions[best] == 1 ? whole + 1 : whole;
      if (_symbols[best].isEmpty) return w == 0 ? _decimal(v) : '$w';
      return w == 0 ? _symbols[best] : '$w ${_symbols[best]}';
    }
    return _decimal(v);
  }

  static String _decimal(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
}

extension IngredientDisplay on Ingredient {
  /// Quantité et unité, recalculées selon [factor] (portions voulues / portions d'origine).
  String display({double factor = 1}) {
    final q = Quantity.scaled(quantity, factor);
    return [q, unit].where((s) => s.isNotEmpty).join(' ');
  }
}
