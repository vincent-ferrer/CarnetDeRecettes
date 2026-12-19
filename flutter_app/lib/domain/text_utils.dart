/// Comparaison de textes sans casse ni accents (équivalent du « folded » Swift).
const Map<String, String> _accentMap = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a',
  'ç': 'c',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
  'ñ': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
  'ý': 'y', 'ÿ': 'y',
};

/// Texte sans espaces autour, en minuscules et sans accents.
String folded(String s) {
  final lower = s.trim().toLowerCase();
  final out = StringBuffer();
  for (final rune in lower.runes) {
    // Ignore les accents « combinants » (lettre + accent séparé).
    if (rune >= 0x0300 && rune <= 0x036F) continue;
    final ch = String.fromCharCode(rune);
    out.write(_accentMap[ch] ?? ch);
  }
  return out.toString();
}

/// Comparaison pour le tri alphabétique (sans casse ni accents).
int compareText(String a, String b) {
  final c = folded(a).compareTo(folded(b));
  return c != 0 ? c : a.compareTo(b);
}
