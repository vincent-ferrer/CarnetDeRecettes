# Matrice de migration — état après le jalon 4b (icône)

Les lignes des jalons 1, 2a et 2b-1 ont passé l'analyse et les tests sur GitHub (annonce du propriétaire) ; le détail test par test n'a pas été relu.

Légende : **Écrit** = code présent, **Testé** = test exécuté avec succès (journal GitHub), **Validé** = vérifié par le propriétaire.

| Fonctionnalité Swift | Équivalent Flutter | Écrit | Testé | Validé | Commentaire |
|---|---|---|---|---|---|
| Modèles et JSON (recette, ingrédient, étape, sauvegarde) | `models.dart` | oui | non | non | Lecture tolérante des anciens fichiers |
| Quantités : nombre, virgule, fraction « a/b » | `quantity.dart` | oui | non | non | « 1 1/2 » n'est pas reconnu (comme en Swift) |
| Affichage des quantités : entier à partir de 10, fractions ¼ ⅓ ½ ⅔ ¾, décimales avec virgule | `quantity.dart` | oui | non | non | Aucun arrondi particulier aux 5 g/ml dans la version Swift |
| Recalcul des portions | `Ingredient.display(factor)` | oui | non | non | |
| Unités de portions et pluriel | `recipe_format.dart` | oui | non | non | Le pluriel n'existe que pour les unités de portions |
| Recherche (nom, ingrédients combinés, étiquettes, identifiant) | `search.dart` | oui | non | non | |
| Filtres : favoris, catégorie, étiquette ; tri par titre | `search.dart` | oui | non | non | Tri approché (sans casse ni accents) |
| Catégories, unités, étiquettes : ajout, renommage, suppression avec déplacement | `library.dart` | oui | non | non | |
| Recette : ajout/mise à jour, duplication, favori, suppression | `library.dart` | oui | non | non | Les photos seront gérées avec le stockage (jalon 2) |
| Import : nouvelles, identiques, conflits, doublons possibles | `library.dart` | oui | non | non | |
| Stockage sur disque (fichier de données, sauvegarde automatique de la version précédente) | `file_storage.dart` | oui | non | non | Web : stockage navigateur à faire (jalon 4) |
| Photos : ajout, remplacement, retrait, duplication, nettoyage des orphelines | `app_controller.dart` | oui | non | non | Le redimensionnement (1 400 px, JPEG) sera fait avec l'interface |
| Sauvegarde / import avec photos | `app_controller.dart` | oui | non | non | Noms de photos contrôlés à l'import |
| Liste : recherche, filtres catégorie/étiquette, onglet Favoris | `ui/recipe_list_page.dart` | oui | non | non | Sélection multiple pour l'export : avec le PDF |
| Fiche : résumé, ingrédients recalculables, étapes, notes, identifiant copiable, favori, dupliquer, supprimer | `ui/recipe_detail_page.dart` | oui | non | non | Boutons « Modifier », « Cuisiner » et « Exporter en PDF » à venir |
| Thème clair/sombre, palette, style « verre » (imitation) | `ui/theme.dart`, `ui/glass.dart` | oui | non | non | Le choix Automatique/Clair/Sombre sera dans les réglages |
| Bandeau « données illisibles » | `ui/home_page.dart` | oui | non | non | |
| Saisie / édition d'une recette : titre, catégorie obligatoire (création possible), portions (quantité + unité configurable, création possible), temps à la minute avec pas de 5 min, ingrédients (quantité libre, unité, réordonnables), étapes (minuteur facultatif, réordonnables), étiquettes avec suggestions, notes | `ui/recipe_edit_page.dart`, `ui/number_stepper.dart` | oui | non | non | Enregistrement : ingrédients sans nom et étapes vides ignorés, comme en Swift |
| Photo : choix, réduction 1 400 px, JPEG 75 | `services/photo_service.dart` | oui | non | non | Permissions iOS/Android à configurer au jalon 4 |
| Mode cuisine : une étape à la fois, progression, texte réglable (18 à 40, enregistré), écran allumé, ingrédients cochables, recalcul des portions (reprise du choix de la fiche) | `ui/cooking_page.dart` | oui | non | non | |
| Minuteurs multiples avec décompte, arrêt, « Terminé » | `app/timer_service.dart` | oui | non | non | Décompte seulement application ouverte |
| Notifications de fin de minuteur (Android, iOS, macOS), même écran verrouillé | `services/local_notifications.dart`, `tool/patch_android.py` | oui | non | non | Test sur un vrai téléphone indispensable ; dans LiveContainer, activer « Fix Local Notifications » |
| Signal sonore et vibration à la fin d'un minuteur application ouverte | `ui/cooking_page.dart` | oui | non | non | |
| Icône définitive : Android (adaptative), iOS, Windows | `assets/icon/`, `flutter_launcher_icons-*.yaml`, workflow | oui | non | non | macOS et Web avec leurs jalons |
| Notifications sur Windows, Web, Linux | — | non | non | non | Non prévu : décompte dans l'application seulement |
| Réglages : apparence (automatique/clair/sombre), taille du texte du mode cuisine | `domain/settings.dart`, `ui/settings_page.dart` | oui | non | non | |
| Gestion des catégories (ajout, renommage, suppression avec déplacement, ordre), étiquettes, unités de portions | `ui/manage_pages.dart` | oui | non | non | |
| Export d'une sauvegarde (JSON identique à la version Swift, photos comprises) | `ui/backup_flow.dart`, `services/file_service.dart` | oui | non | non | Sur le Web : à vérifier au jalon 4 |
| Import : analyse, conflits, doublons possibles, résumé | `ui/backup_flow.dart`, `ui/import_review_page.dart` | oui | non | non | Reprise des recettes de l'app Swift à tester avec un vrai fichier |
| Numéro de version affiché | `services/app_info.dart` | oui | non | non | |
| Export PDF d'une recette seule (A4, style livre de cuisine, avec ou sans photo, sans minuteur, quantités de référence) | `pdf/recipe_pdf.dart` | oui | non | non | Police IBM Plex Serif à la place de New York ; mise en page refaite avec la bibliothèque `pdf` |
| Recueil PDF : couverture, sommaire (catégorie puis A–Z), recettes, index A–Z et par étiquette, numéros de page exacts | `pdf/recipe_pdf.dart` | oui | non | non | Pagination en deux passes |
| Aperçu, impression, partage, enregistrement du PDF | `ui/pdf_preview_page.dart` | oui | non | non | Dépend de la plateforme ; Web à vérifier |
| Sélection de plusieurs recettes pour l'export | `ui/recipe_list_page.dart` | oui | non | non | |
| Connexion Google, synchronisation Drive | — | non | non | non | Jalons 6 à 8 |
