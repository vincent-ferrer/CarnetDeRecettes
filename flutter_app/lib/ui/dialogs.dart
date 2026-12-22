import 'package:material_ui/material_ui.dart';

/// Boîte de dialogue demandant un texte (nom de catégorie, d'unité…).
/// Renvoie le texte sans espaces autour, ou `null` si annulé ou vide.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  required String label,
  String initial = '',
  String confirm = 'Ajouter',
}) async {
  final result = await showDialog<String>(
    context: context,
    builder: (_) => _PromptDialog(title: title, label: label, initial: initial, confirm: confirm),
  );
  final text = result?.trim() ?? '';
  return text.isEmpty ? null : text;
}

class _PromptDialog extends StatefulWidget {
  const _PromptDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.confirm,
  });

  final String title;
  final String label;
  final String initial;
  final String confirm;

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final TextEditingController _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const ValueKey('prompt-field'),
        controller: _text,
        autofocus: true,
        decoration: InputDecoration(labelText: widget.label),
        onSubmitted: (v) => Navigator.of(context).pop(v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Annuler')),
        TextButton(
          key: const ValueKey('prompt-confirm'),
          onPressed: () => Navigator.of(context).pop(_text.text),
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

/// Message simple avec un bouton « OK ».
Future<void> showMessage(BuildContext context, String title, String message) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          key: const ValueKey('message-ok'),
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

/// Demande à choisir parmi [options] (par exemple la catégorie de destination).
Future<String?> chooseOption(
  BuildContext context, {
  required String title,
  required String message,
  required List<String> options,
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(title),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Text(message),
        ),
        for (final o in options)
          SimpleDialogOption(
            key: ValueKey('option-$o'),
            onPressed: () => Navigator.of(ctx).pop(o),
            child: Text(o),
          ),
      ],
    ),
  );
}

/// Demande une confirmation. `true` si l'utilisateur valide.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirm = 'Supprimer',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Annuler')),
        TextButton(
          key: const ValueKey('confirm-action'),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return result ?? false;
}
