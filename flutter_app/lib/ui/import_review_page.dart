import 'package:material_ui/material_ui.dart';

import '../domain/library.dart';
import '../domain/models.dart';
import '../domain/recipe_format.dart';
import 'app_scope.dart';
import 'glass.dart';
import 'theme.dart';

/// Écran des conflits d'import : pour chaque recette en conflit ou en doublon
/// possible, l'utilisateur choisit ce qu'il veut garder. Rien n'est appliqué
/// avant d'avoir tout décidé et validé. Renvoie le résumé de l'import (ou `null` si annulé).
class ImportReviewPage extends StatefulWidget {
  const ImportReviewPage({super.key, required this.analysis});

  final ImportAnalysis analysis;

  @override
  State<ImportReviewPage> createState() => _ImportReviewPageState();
}

class _ImportReviewPageState extends State<ImportReviewPage> {
  final Map<String, ConflictChoice> _conflictChoices = {};
  final Map<String, DuplicateChoice> _duplicateChoices = {};
  bool _applying = false;

  int get _remaining =>
      (widget.analysis.conflicts.length - _conflictChoices.length) +
      (widget.analysis.possibleDuplicates.length - _duplicateChoices.length);

  Future<void> _finish() async {
    final controller = AppScope.of(context);
    final navigator = Navigator.of(context);
    setState(() => _applying = true);
    final summary = await controller.applyImport(
      widget.analysis,
      conflictChoices: _conflictChoices,
      duplicateChoices: _duplicateChoices,
    );
    navigator.pop(summary);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final a = widget.analysis;
    final remaining = _remaining;
    final intro = StringBuffer();
    if (a.conflicts.isNotEmpty) {
      intro.write('${a.conflicts.length} recette${a.conflicts.length > 1 ? 's existent' : ' existe'} déjà avec des différences');
    }
    if (a.possibleDuplicates.isNotEmpty) {
      intro.write(intro.isEmpty ? '' : ' et ');
      intro.write('${a.possibleDuplicates.length} ${a.possibleDuplicates.length > 1 ? 'sont des doublons possibles' : 'est un doublon possible'}');
    }
    intro.write('. Choisis quoi faire pour chacune.');

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                children: [
                  Text('Conflits d’import', style: serifStyle(context, 30)),
                  const SizedBox(height: 6),
                  Text(intro.toString(), style: TextStyle(color: c.muted, height: 1.35)),
                  const SizedBox(height: 12),
                  GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Text(
                      '${a.added.length} recette${a.added.length > 1 ? 's nouvelles ajoutées' : ' nouvelle ajoutée'} · '
                      '${a.identicalCount} identique${a.identicalCount > 1 ? 's ignorées' : ' ignorée'}',
                      style: TextStyle(color: c.ink),
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final conflict in a.conflicts) _conflictCard(context, conflict),
                  for (final dup in a.possibleDuplicates) _duplicateCard(context, dup),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  OutlinedButton(
                    key: const ValueKey('cancel-import'),
                    onPressed: _applying ? null : () => Navigator.of(context).pop(),
                    child: const Text('Annuler'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('finish-import'),
                      onPressed: remaining == 0 && !_applying ? _finish : null,
                      child: Text(remaining == 0 ? 'Terminer' : 'Terminer · $remaining choix restant${remaining > 1 ? 's' : ''}'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, {required String title, Widget? badge, required String detail, required Widget options}) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.ink))),
                if (badge != null) badge,
              ],
            ),
            const SizedBox(height: 2),
            Text(detail, style: TextStyle(fontSize: 13, color: c.muted)),
            const SizedBox(height: 10),
            options,
          ],
        ),
      ),
    );
  }

  Widget _conflictCard(BuildContext context, ImportConflict conflict) {
    return _card(
      context,
      title: conflict.incoming.title,
      detail: 'Différences : ${conflict.differences.join(', ')}',
      options: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _OptionTile(
              key: ValueKey('conflict-${conflict.id}-app'),
              title: 'Version de l’app',
              subtitle: 'Modifiée le ${formatDateFr(conflict.local.modifiedAt)}',
              selected: _conflictChoices[conflict.id] == ConflictChoice.keepApp,
              onTap: () => setState(() => _conflictChoices[conflict.id] = ConflictChoice.keepApp),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _OptionTile(
              key: ValueKey('conflict-${conflict.id}-file'),
              title: 'Version du fichier',
              subtitle: 'Modifiée le ${formatDateFr(conflict.incoming.modifiedAt)}',
              selected: _conflictChoices[conflict.id] == ConflictChoice.takeFile,
              onTap: () => setState(() => _conflictChoices[conflict.id] = ConflictChoice.takeFile),
            ),
          ),
        ],
      ),
    );
  }

  Widget _duplicateCard(BuildContext context, PossibleDuplicate dup) {
    final c = AppColors.of(context);
    String shortOf(Recipe r) => '${r.shortId.substring(0, r.shortId.length < 4 ? r.shortId.length : 4)}…';
    Widget option(String keySuffix, String title, DuplicateChoice choice) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _OptionTile(
            key: ValueKey('dup-${dup.id}-$keySuffix'),
            title: title,
            selected: _duplicateChoices[dup.id] == choice,
            onTap: () => setState(() => _duplicateChoices[dup.id] = choice),
          ),
        );
    return _card(
      context,
      title: dup.incoming.title,
      badge: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: c.clay.withAlpha(46), borderRadius: BorderRadius.circular(13)),
        child: Text('Doublon possible', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.clay)),
      ),
      detail: 'Même titre, identifiants différents (${shortOf(dup.local)} et ${shortOf(dup.incoming)})',
      options: Column(
        children: [
          option('both', 'Garder les deux recettes', DuplicateChoice.keepBoth),
          option('replace', 'Remplacer celle de l’app par celle du fichier', DuplicateChoice.replaceWithFile),
          option('ignore', 'Ignorer celle du fichier', DuplicateChoice.ignoreFile),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: selected ? c.sage.withAlpha(31) : null,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? c.sage : c.line, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 18, color: c.sage),
                  const SizedBox(width: 6),
                  Expanded(child: Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.ink))),
                ],
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(subtitle!, style: TextStyle(fontSize: 12, color: c.muted)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
