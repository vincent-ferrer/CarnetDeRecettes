import 'models.dart';

const List<String> _months = [
  'janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin',
  'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.',
];

const List<String> _monthsLong = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];

/// Date en toutes lettres, par exemple « 3 décembre 2026 ».
String formatDateFrLong(DateTime d) {
  final local = d.toLocal();
  return '${local.day} ${_monthsLong[local.month - 1]} ${local.year}';
}

/// Date lisible en français, par exemple « 3 déc. 2026 ».
String formatDateFr(DateTime d) {
  final local = d.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}

String durationText(int minutes) {
  if (minutes <= 0) return '—';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  if (m == 0) return '$h h';
  return '$h h $m';
}

/// Unités de portions (« personne », « part », « biscuit »…), au singulier.
class ServingUnit {
  static const List<String> defaults = ['personne', 'part', 'biscuit'];

  static String label(String unit, int count) {
    final u = unit.trim().isEmpty ? 'personne' : unit.trim();
    if (count > 1 && !'sxz'.contains(u[u.length - 1])) return '${u}s';
    return u;
  }
}

extension RecipeFormat on Recipe {
  /// Identifiant sans tirets, en minuscules (32 caractères hexadécimaux).
  String get idString => id.replaceAll('-', '').toLowerCase();

  /// Les 8 premiers caractères, affichés discrètement sur la fiche.
  String get shortId => idString.substring(0, idString.length < 8 ? idString.length : 8);

  String get servingsText => '$servings ${ServingUnit.label(servingsUnit, servings)}';

  String get metaLine {
    final parts = <String>[category.isEmpty ? 'Sans catégorie' : category, servingsText];
    final total = prepMinutes + cookMinutes;
    if (total > 0) parts.add(durationText(total));
    return parts.join(' · ');
  }
}
