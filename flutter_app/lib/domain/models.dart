import 'dart:convert';

import 'uuid.dart';

/// Date courante en UTC, sans fraction de seconde (comme la version Swift).
DateTime nowTruncated() {
  final n = DateTime.now().toUtc();
  return DateTime.utc(n.year, n.month, n.day, n.hour, n.minute, n.second);
}

/// Date au format ISO 8601 sans fraction de seconde (ex. 2026-12-13T10:00:00Z),
/// le format attendu par la version Swift.
String formatIso(DateTime d) {
  final u = d.toUtc();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${u.year.toString().padLeft(4, '0')}-${two(u.month)}-${two(u.day)}'
      'T${two(u.hour)}:${two(u.minute)}:${two(u.second)}Z';
}

DateTime? _parseIso(Object? v) {
  if (v is! String) return null;
  return DateTime.tryParse(v)?.toUtc();
}

String _readId(Object? v) {
  if (v is String && v.trim().isNotEmpty) return normalizeUuid(v);
  return newUuid();
}

String _str(Object? v, [String fallback = '']) => v is String ? v : fallback;
int _int(Object? v, int fallback) => v is num ? v.toInt() : fallback;
bool _bool(Object? v, bool fallback) => v is bool ? v : fallback;
List<String> _strList(Object? v) =>
    v is List ? v.whereType<String>().toList() : <String>[];

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

class Ingredient {
  const Ingredient({
    required this.id,
    this.quantity = '',
    this.unit = '',
    this.name = '',
  });

  factory Ingredient.create({String quantity = '', String unit = '', String name = ''}) =>
      Ingredient(id: newUuid(), quantity: quantity, unit: unit, name: name);

  factory Ingredient.fromJson(Map<String, dynamic> j) => Ingredient(
        id: _readId(j['id']),
        quantity: _str(j['quantity']),
        unit: _str(j['unit']),
        name: _str(j['name']),
      );

  final String id;
  final String quantity;
  final String unit;
  final String name;

  Ingredient copyWith({String? id, String? quantity, String? unit, String? name}) => Ingredient(
        id: id ?? this.id,
        quantity: quantity ?? this.quantity,
        unit: unit ?? this.unit,
        name: name ?? this.name,
      );

  Map<String, dynamic> toJson() => {
        'id': id.toUpperCase(),
        'quantity': quantity,
        'unit': unit,
        'name': name,
      };

  @override
  bool operator ==(Object other) =>
      other is Ingredient &&
      other.id == id &&
      other.quantity == quantity &&
      other.unit == unit &&
      other.name == name;

  @override
  int get hashCode => Object.hash(id, quantity, unit, name);
}

class RecipeStep {
  const RecipeStep({required this.id, this.text = '', this.timerMinutes});

  factory RecipeStep.create({String text = '', int? timerMinutes}) =>
      RecipeStep(id: newUuid(), text: text, timerMinutes: timerMinutes);

  factory RecipeStep.fromJson(Map<String, dynamic> j) => RecipeStep(
        id: _readId(j['id']),
        text: _str(j['text']),
        timerMinutes: j['timerMinutes'] is num ? (j['timerMinutes'] as num).toInt() : null,
      );

  final String id;
  final String text;
  final int? timerMinutes;

  RecipeStep copyWith({String? id, String? text, int? timerMinutes, bool clearTimer = false}) =>
      RecipeStep(
        id: id ?? this.id,
        text: text ?? this.text,
        timerMinutes: clearTimer ? null : (timerMinutes ?? this.timerMinutes),
      );

  Map<String, dynamic> toJson() => {
        'id': id.toUpperCase(),
        'text': text,
        if (timerMinutes != null) 'timerMinutes': timerMinutes,
      };

  @override
  bool operator ==(Object other) =>
      other is RecipeStep &&
      other.id == id &&
      other.text == text &&
      other.timerMinutes == timerMinutes;

  @override
  int get hashCode => Object.hash(id, text, timerMinutes);
}

class Recipe {
  const Recipe({
    required this.id,
    required this.modifiedAt,
    this.title = '',
    this.category = '',
    this.tags = const [],
    this.servings = 4,
    this.servingsUnit = 'personne',
    this.prepMinutes = 0,
    this.cookMinutes = 0,
    this.ingredients = const [],
    this.steps = const [],
    this.notes = '',
    this.isFavorite = false,
    this.photoFile,
  });

  /// Nouvelle recette vide avec un identifiant neuf.
  factory Recipe.blank() => Recipe(id: newUuid(), modifiedAt: nowTruncated());

  factory Recipe.fromJson(Map<String, dynamic> j) {
    final ingredients = j['ingredients'];
    final steps = j['steps'];
    return Recipe(
      id: _readId(j['id']),
      title: _str(j['title']),
      category: _str(j['category']),
      tags: _strList(j['tags']),
      servings: _int(j['servings'], 4),
      servingsUnit: _str(j['servingsUnit'], 'personne'),
      prepMinutes: _int(j['prepMinutes'], 0),
      cookMinutes: _int(j['cookMinutes'], 0),
      ingredients: ingredients is List
          ? ingredients.whereType<Map<String, dynamic>>().map(Ingredient.fromJson).toList()
          : const <Ingredient>[],
      steps: steps is List
          ? steps.whereType<Map<String, dynamic>>().map(RecipeStep.fromJson).toList()
          : const <RecipeStep>[],
      notes: _str(j['notes']),
      isFavorite: _bool(j['isFavorite'], false),
      photoFile: j['photoFile'] is String ? j['photoFile'] as String : null,
      modifiedAt: _parseIso(j['modifiedAt']) ?? nowTruncated(),
    );
  }

  final String id;
  final String title;
  final String category;
  final List<String> tags;
  final int servings;
  final String servingsUnit;
  final int prepMinutes;
  final int cookMinutes;
  final List<Ingredient> ingredients;
  final List<RecipeStep> steps;
  final String notes;
  final bool isFavorite;
  final String? photoFile;
  final DateTime modifiedAt;

  Recipe copyWith({
    String? id,
    String? title,
    String? category,
    List<String>? tags,
    int? servings,
    String? servingsUnit,
    int? prepMinutes,
    int? cookMinutes,
    List<Ingredient>? ingredients,
    List<RecipeStep>? steps,
    String? notes,
    bool? isFavorite,
    String? photoFile,
    bool clearPhotoFile = false,
    DateTime? modifiedAt,
  }) =>
      Recipe(
        id: id ?? this.id,
        title: title ?? this.title,
        category: category ?? this.category,
        tags: tags ?? this.tags,
        servings: servings ?? this.servings,
        servingsUnit: servingsUnit ?? this.servingsUnit,
        prepMinutes: prepMinutes ?? this.prepMinutes,
        cookMinutes: cookMinutes ?? this.cookMinutes,
        ingredients: ingredients ?? this.ingredients,
        steps: steps ?? this.steps,
        notes: notes ?? this.notes,
        isFavorite: isFavorite ?? this.isFavorite,
        photoFile: clearPhotoFile ? null : (photoFile ?? this.photoFile),
        modifiedAt: modifiedAt ?? this.modifiedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id.toUpperCase(),
        'title': title,
        'category': category,
        'tags': tags,
        'servings': servings,
        'servingsUnit': servingsUnit,
        'prepMinutes': prepMinutes,
        'cookMinutes': cookMinutes,
        'ingredients': ingredients.map((e) => e.toJson()).toList(),
        'steps': steps.map((e) => e.toJson()).toList(),
        'notes': notes,
        'isFavorite': isFavorite,
        if (photoFile != null) 'photoFile': photoFile,
        'modifiedAt': formatIso(modifiedAt),
      };

  @override
  bool operator ==(Object other) =>
      other is Recipe &&
      other.id == id &&
      other.title == title &&
      other.category == category &&
      _listEquals(other.tags, tags) &&
      other.servings == servings &&
      other.servingsUnit == servingsUnit &&
      other.prepMinutes == prepMinutes &&
      other.cookMinutes == cookMinutes &&
      _listEquals(other.ingredients, ingredients) &&
      _listEquals(other.steps, steps) &&
      other.notes == notes &&
      other.isFavorite == isFavorite &&
      other.photoFile == photoFile &&
      other.modifiedAt == modifiedAt;

  @override
  int get hashCode => Object.hash(id, title, category, servings, servingsUnit, modifiedAt);
}

/// Fichier de sauvegarde (même format JSON que la version Swift).
class BackupFile {
  BackupFile({
    this.version = 1,
    DateTime? exportedAt,
    this.categories = const [],
    this.servingUnits = const [],
    this.recipes = const [],
    this.photos = const {},
  }) : exportedAt = exportedAt ?? nowTruncated();

  /// Lecture tolérante : les champs absents prennent leur valeur par défaut,
  /// comme dans la version Swift (anciennes sauvegardes sans unités de portions).
  factory BackupFile.fromJson(Map<String, dynamic> j) {
    final recipes = j['recipes'];
    final photos = j['photos'];
    return BackupFile(
      version: _int(j['version'], 1),
      exportedAt: _parseIso(j['exportedAt']),
      categories: _strList(j['categories']),
      servingUnits: _strList(j['servingUnits']),
      recipes: recipes is List
          ? recipes.whereType<Map<String, dynamic>>().map(Recipe.fromJson).toList()
          : const <Recipe>[],
      photos: photos is Map
          ? {
              for (final e in photos.entries)
                if (e.value is String) e.key.toString(): e.value as String,
            }
          : const <String, String>{},
    );
  }

  /// Décode le texte d'une sauvegarde. Lève une [FormatException] si ce n'est
  /// pas un objet JSON.
  factory BackupFile.decode(String text) {
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Le fichier n\'est pas une sauvegarde valide.');
    }
    return BackupFile.fromJson(decoded);
  }

  final int version;
  final DateTime exportedAt;
  final List<String> categories;
  final List<String> servingUnits;
  final List<Recipe> recipes;

  /// Photos encodées en base64, indexées par nom de fichier.
  final Map<String, String> photos;

  Map<String, dynamic> toJson() => {
        'version': version,
        'exportedAt': formatIso(exportedAt),
        'categories': categories,
        'servingUnits': servingUnits,
        'recipes': recipes.map((r) => r.toJson()).toList(),
        'photos': photos,
      };

  String encode() => jsonEncode(toJson());
}
