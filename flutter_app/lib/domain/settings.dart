/// Apparence : suivre le téléphone ou l'ordinateur, ou forcer clair / sombre.
enum AppearanceMode { auto, light, dark }

/// Réglages de l'application (enregistrés dans un fichier à part).
class AppSettings {
  const AppSettings({this.appearance = AppearanceMode.auto, this.cookingTextSize = defaultCookingTextSize});

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    final a = j['appearance'];
    final s = j['cookingTextSize'];
    return AppSettings(
      appearance: AppearanceMode.values.firstWhere(
        (m) => m.name == a,
        orElse: () => AppearanceMode.auto,
      ),
      cookingTextSize: s is num ? clampTextSize(s.toDouble()) : defaultCookingTextSize,
    );
  }

  static const double defaultCookingTextSize = 26;
  static const double minCookingTextSize = 18;
  static const double maxCookingTextSize = 40;

  static double clampTextSize(double v) =>
      v < minCookingTextSize ? minCookingTextSize : (v > maxCookingTextSize ? maxCookingTextSize : v);

  final AppearanceMode appearance;
  final double cookingTextSize;

  AppSettings copyWith({AppearanceMode? appearance, double? cookingTextSize}) => AppSettings(
        appearance: appearance ?? this.appearance,
        cookingTextSize: clampTextSize(cookingTextSize ?? this.cookingTextSize),
      );

  Map<String, dynamic> toJson() => {
        'appearance': appearance.name,
        'cookingTextSize': cookingTextSize,
      };
}
