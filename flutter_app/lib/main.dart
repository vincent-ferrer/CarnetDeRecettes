import 'package:flutter/widgets.dart';

/// Point d'entrée provisoire (jalon 1) : l'interface sera reconstruite au jalon 2.
void main() {
  runApp(
    const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: Text('Carnet de recettes — socle Flutter (jalon 1)')),
    ),
  );
}
