import 'package:material_ui/material_ui.dart';

import '../domain/library.dart';
import 'app_scope.dart';
import 'dialogs.dart';
import 'import_review_page.dart';

String _two(int v) => v.toString().padLeft(2, '0');

/// Exporte une sauvegarde complète vers un fichier choisi par l'utilisateur.
Future<void> runExport(BuildContext context) async {
  final controller = AppScope.of(context);
  final files = AppScope.filesOf(context);
  final messenger = ScaffoldMessenger.of(context);
  final now = DateTime.now();
  final name = 'Carnet-de-recettes-${now.year}-${_two(now.month)}-${_two(now.day)}.json';
  try {
    final text = await controller.exportBackup();
    final saved = await files.saveBackup(name, text);
    if (saved) {
      messenger.showSnackBar(const SnackBar(content: Text('Sauvegarde enregistrée')));
    }
  } on Exception catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Export impossible : $e')));
  }
}

/// Importe une sauvegarde : analyse, écran de conflits si nécessaire, puis résumé.
Future<void> runImport(BuildContext context) async {
  final controller = AppScope.of(context);
  final files = AppScope.filesOf(context);
  final navigator = Navigator.of(context);

  String? text;
  try {
    text = await files.pickBackupText();
  } on FormatException {
    if (context.mounted) await _invalid(context);
    return;
  }
  if (text == null) return;

  ImportAnalysis analysis;
  try {
    analysis = controller.analyzeBackup(text);
  } on FormatException {
    if (context.mounted) await _invalid(context);
    return;
  }

  ImportSummary? summary;
  if (analysis.conflicts.isEmpty && analysis.possibleDuplicates.isEmpty) {
    summary = await controller.applyImport(analysis);
  } else {
    summary = await navigator.push<ImportSummary>(
      MaterialPageRoute<ImportSummary>(builder: (_) => ImportReviewPage(analysis: analysis)),
    );
  }
  if (summary != null && context.mounted) {
    await showMessage(context, 'Import terminé', summary.message);
  }
}

Future<void> _invalid(BuildContext context) =>
    showMessage(context, 'Fichier illisible', 'Ce fichier n’est pas une sauvegarde valide.');
