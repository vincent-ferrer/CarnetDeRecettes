# Matrice de migration — état après le jalon 1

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
| Stockage sur disque, photos | — | non | non | non | Jalon 2 |
| Écrans, mode cuisine, minuteurs | — | non | non | non | Jalon 2 |
| Export PDF | — | non | non | non | Jalon 3 |
| Connexion Google, synchronisation Drive | — | non | non | non | Jalons 6 à 8 |
