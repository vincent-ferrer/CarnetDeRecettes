import 'package:material_ui/material_ui.dart';

import '../domain/models.dart';
import 'app_scope.dart';
import 'dialogs.dart';

String _safeFileName(String title) {
  final cleaned = title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-').trim();
  return cleaned.isEmpty ? 'Recette' : cleaned;
}

/// Fabrique le PDF des recettes données (une seule : la recette seule ; plusieurs :
/// un recueil) puis l'affiche. Le PDF utilise toujours les quantités saisies
/// dans la recette, jamais un recalcul temporaire.
Future<void> exportRecipesPdf(BuildContext context, List<Recipe> recipes) async {
  if (recipes.isEmpty) return;
  final controller = AppScope.of(context);
  final service = AppScope.pdfServiceOf(context);
  final presenter = AppScope.pdfPresenterOf(context);
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(const SnackBar(content: Text('Création du PDF…'), duration: Duration(seconds: 30)));
  try {
    final bytes = await service.build(
      recipes: recipes,
      categoryOrder: List<String>.of(controller.library.categories),
      photoLoader: controller.photoBytes,
    );
    messenger.hideCurrentSnackBar();
    if (!context.mounted) return;
    final name = recipes.length == 1 ? '${_safeFileName(recipes.first.title)}.pdf' : 'Carnet de recettes.pdf';
    await presenter.show(context, bytes: bytes, fileName: name);
  } on Exception catch (e) {
    messenger.hideCurrentSnackBar();
    if (context.mounted) {
      await showMessage(context, 'PDF impossible', 'La création du PDF a échoué : $e');
    }
  }
}
