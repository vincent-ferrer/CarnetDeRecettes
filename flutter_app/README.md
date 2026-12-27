# Carnet de recettes — version Flutter

Migration de l'application Swift vers Flutter.

- **Jalon 1 (validé : analyse et tests au vert sur GitHub)** : socle et règles métier.
- **Jalon 2a (à vérifier sur GitHub)** : stockage local, photos, contrôleur d'état, sauvegarde et import.
- **Jalon 2b-1 (validé : au vert sur GitHub)** : premières interfaces (thème clair/sombre, liste avec recherche et filtres, onglets, fiche avec recalcul des portions). 
- **Jalon 2b-2 (validé : au vert sur GitHub)** : saisie et modification d'une recette (photo, catégorie obligatoire, portions avec unité configurable, temps à la minute avec pas de 5 min, ingrédients et étapes réordonnables, minuteurs, étiquettes, notes). Pas encore de mode cuisine, de réglages ni de PDF.
- **Jalon 2b-3 (validé : au vert sur GitHub)** : mode cuisine (étape par étape, texte réglable et enregistré, écran toujours allumé via `wakelock_plus`, ingrédients cochables avec recalcul des portions, plusieurs minuteurs). **Les notifications de fin de minuteur ne sont pas encore faites** : les minuteurs sonnent seulement tant que l'application est ouverte (l'écran reste allumé pendant le mode cuisine).
- **Jalon 2b-4 (validé : au vert sur GitHub)** : réglages, sauvegarde (export), import avec écran de conflits, gestion des catégories, étiquettes et unités. Après ce lot, l'application est utilisable au quotidien, sans PDF ni notifications de minuteur.
- **Jalon 3 (validé : au vert sur GitHub)** : export PDF A4 style livre de cuisine (recette seule ou recueil avec couverture, sommaire par catégorie puis ordre alphabétique, index A–Z et par étiquette, numéros de page exacts), aperçu, impression, partage et enregistrement (`pdf`, `printing`), polices IBM Plex Serif embarquées (licence SIL OFL, `assets/fonts/OFL-IBMPlex.txt`).
- **Jalon 4a (validé : au vert sur GitHub)** : notifications de fin de minuteur (Android, iOS, macOS) avec `flutter_local_notifications`, signal sonore et vibration quand un minuteur se termine application ouverte. Sur Windows, Web et Linux : décompte visible dans l'application seulement. Android demande un réglage des fichiers générés : `tool/patch_android.py`, à lancer après `flutter create` (déjà prévu dans le workflow de compilation, voir ci-dessous).
- **Jalon 4b (à vérifier sur GitHub)** : icône définitive pour Android (icône adaptative), iOS et Windows, générée lors de la compilation.

## Contenu du jalon 1

| Fichier | Rôle |
|---|---|
| `lib/domain/models.dart` | Recette, ingrédient, étape, sauvegarde. JSON **identique** à la version Swift (identifiants en majuscules, dates sans fraction de seconde, lecture tolérante des anciens fichiers). |
| `lib/domain/quantity.dart` | Lecture et affichage des quantités (virgule, fractions « 1/2 », ¼ ⅓ ½ ⅔ ¾), recalcul selon les portions. |
| `lib/domain/recipe_format.dart` | Durées, unités de portions (pluriel automatique), identifiant court, ligne de résumé. |
| `lib/domain/search.dart` | Recherche (nom, ingrédients combinés, étiquettes, identifiant) et filtres de la liste. |
| `lib/domain/library.dart` | Catégories, unités, étiquettes, doublons, **analyse et application d'un import** (nouvelles, identiques, conflits, doublons possibles). |
| `lib/storage/storage.dart` | Interface de stockage (fichier de données, photos) + stockage en mémoire pour les tests. |
| `lib/storage/file_storage.dart` | Stockage dans un dossier : écriture sûre (fichier temporaire), version précédente conservée en `.bak`, noms de photos contrôlés. |
| `lib/app/app_controller.dart` | État de l'application : chargement (reprise automatique depuis la version précédente si le fichier est illisible, écritures bloquées sinon), enregistrement, photos, duplication, sauvegarde et import. |
| `lib/ui/` | Interface (bibliothèque `material_ui`, la version autonome de Material depuis Flutter 3.50) : thème, carte « verre », navigation, liste, fiche. |
| `lib/services/photo_service.dart` | Choix d'une photo (`image_picker`) et réduction à 1 400 px en JPEG qualité 75 (`image`), comme la version Swift. |
| `lib/app/timer_service.dart` | Minuteurs multiples (heure injectable pour les tests) et interface de notification (pas encore branchée). |
| `lib/services/screen_awake.dart` | Maintien de l'écran allumé. |
| `lib/domain/settings.dart` | Réglages : apparence (auto/clair/sombre) et taille du texte du mode cuisine. |
| `lib/ui/cooking_page.dart` | Mode cuisine. |
| `lib/ui/settings_page.dart`, `lib/ui/manage_pages.dart` | Réglages : apparence, gestion des catégories (réordonnables), étiquettes et unités de portions, sauvegarde, version. |
| `lib/ui/backup_flow.dart`, `lib/ui/import_review_page.dart` | Export, import et écran des conflits (version de l'app ou du fichier, doublons possibles). |
| `lib/services/file_service.dart`, `lib/services/app_info.dart` | Choix/enregistrement de fichiers (`file_picker`) et numéro de version (`package_info_plus`). |
| `lib/pdf/recipe_pdf.dart` | Fabrication du PDF (recette seule ou recueil, deux passes pour les numéros de page, deux colonnes ou une colonne selon la longueur). |
| `lib/services/pdf_service.dart`, `lib/ui/pdf_preview_page.dart`, `lib/ui/pdf_flow.dart` | Chargement des polices, aperçu/impression/partage/enregistrement, déroulé de l'export depuis la fiche ou la sélection. |
| `lib/services/local_notifications.dart` | Notifications système programmées à l'échéance d'un minuteur (permission demandée au premier minuteur). |
| `tool/patch_android.py` | Ajoute permissions, récepteurs et « desugaring » dans le dossier Android généré. À lancer après `flutter create --platforms=android` ; sans danger si relancé. |
| `assets/icon/`, `icons-*.yaml` | Icône définitive (livre de recettes, fond sauge) et sa configuration par plateforme ; les icônes de chaque système sont générées par le workflow de compilation avec `flutter_launcher_icons` (outil installé à part, pas dans les dépendances de l'application). Les fichiers de configuration ne s'appellent volontairement pas `flutter_launcher_icons-*.yaml` : l'outil les prendrait pour des « flavors » et lancerait les trois plateformes à chaque fois. |
| `lib/main.dart` | Démarrage : dossier de données de l'appareil (`path_provider`), chargement, lancement. Non adapté au Web pour l'instant. |
| `test/` | Tests unitaires et tests d'écrans de tout ce qui précède. |

## Vérifier (GitHub Actions)

Le workflow `.github/workflows/flutter-ci.yml` lance `flutter analyze` puis `flutter test` à chaque envoi de code dans `flutter_app/`.
**Ces vérifications n'ont pas encore été exécutées** : le code a été écrit sans pouvoir le compiler.

## Vérifier sur ton PC Windows (facultatif)

Avec Flutter installé : `cd flutter_app`, puis `flutter pub get`, `flutter analyze`, `flutter test`.

## Différences connues avec la version Swift

- Le tri alphabétique ignore casse et accents mais ne suit pas exactement les règles de langue d'iOS.
- La lecture des nombres refuse l'écriture hexadécimale ou spéciale (« 0x10 », « inf ») que Swift pourrait accepter.
