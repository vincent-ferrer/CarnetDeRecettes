# Carnet de recettes — version Flutter

Migration de l'application Swift vers Flutter. **Jalon 1 : socle et règles métier** (aucune interface pour l'instant).

## Contenu du jalon 1

| Fichier | Rôle |
|---|---|
| `lib/domain/models.dart` | Recette, ingrédient, étape, sauvegarde. JSON **identique** à la version Swift (identifiants en majuscules, dates sans fraction de seconde, lecture tolérante des anciens fichiers). |
| `lib/domain/quantity.dart` | Lecture et affichage des quantités (virgule, fractions « 1/2 », ¼ ⅓ ½ ⅔ ¾), recalcul selon les portions. |
| `lib/domain/recipe_format.dart` | Durées, unités de portions (pluriel automatique), identifiant court, ligne de résumé. |
| `lib/domain/search.dart` | Recherche (nom, ingrédients combinés, étiquettes, identifiant) et filtres de la liste. |
| `lib/domain/library.dart` | Catégories, unités, étiquettes, doublons, **analyse et application d'un import** (nouvelles, identiques, conflits, doublons possibles). |
| `test/` | Tests unitaires de tout ce qui précède. |

## Vérifier (GitHub Actions)

Le workflow `.github/workflows/flutter-ci.yml` lance `flutter analyze` puis `flutter test` à chaque envoi de code dans `flutter_app/`.
**Ces vérifications n'ont pas encore été exécutées** : le code a été écrit sans pouvoir le compiler.

## Vérifier sur ton PC Windows (facultatif)

Avec Flutter installé : `cd flutter_app`, puis `flutter pub get`, `flutter analyze`, `flutter test`.

## Différences connues avec la version Swift

- Le tri alphabétique ignore casse et accents mais ne suit pas exactement les règles de langue d'iOS.
- La lecture des nombres refuse l'écriture hexadécimale ou spéciale (« 0x10 », « inf ») que Swift pourrait accepter.
