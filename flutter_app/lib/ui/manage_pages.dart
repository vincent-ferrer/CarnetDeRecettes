import 'package:material_ui/material_ui.dart';

import '../app/app_controller.dart';
import 'app_scope.dart';
import 'dialogs.dart';
import 'glass.dart';
import 'theme.dart';

/// Liste modifiable (catégories, étiquettes, unités de portions) : ajout,
/// renommage au toucher, suppression, et réordonnancement si demandé.
class _ManageList extends StatelessWidget {
  const _ManageList({
    required this.title,
    required this.items,
    required this.countOf,
    required this.onRename,
    required this.onDelete,
    required this.canDelete,
    this.onAdd,
    this.addLabel = 'Ajouter',
    this.addTitle = 'Nouvel élément',
    this.onReorder,
    this.footer,
  });

  final String title;
  final List<String> items;
  final int Function(String) countOf;
  final Future<void> Function(String oldName, String newName) onRename;
  final Future<void> Function(BuildContext context, String name) onDelete;
  final bool canDelete;
  final Future<void> Function(String name)? onAdd;
  final String addLabel;
  final String addTitle;
  final Future<void> Function(int oldIndex, int newIndex)? onReorder;
  final String? footer;

  Widget _row(BuildContext context, String name, {int? index}) {
    final c = AppColors.of(context);
    final n = countOf(name);
    return ListTile(
      key: ValueKey('manage-item-$name'),
      leading: index == null
          ? null
          : ReorderableDragStartListener(index: index, child: Icon(Icons.drag_handle, color: c.muted)),
      title: Text(name, style: TextStyle(color: c.ink)),
      subtitle: Text(n == 0 ? 'Aucune recette' : '$n recette${n > 1 ? 's' : ''}', style: TextStyle(color: c.muted)),
      onTap: () async {
        final newName = await promptText(
          context,
          title: 'Renommer',
          label: 'Nouveau nom',
          initial: name,
          confirm: 'Enregistrer',
        );
        if (newName != null && newName != name) await onRename(name, newName);
      },
      trailing: IconButton(
        key: ValueKey('manage-delete-$name'),
        tooltip: 'Supprimer « $name »',
        icon: const Icon(Icons.delete_outline),
        onPressed: canDelete ? () => onDelete(context, name) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final reorder = onReorder;
    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: serifStyle(context, 20)),
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          GlassCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Rien pour l’instant.', style: TextStyle(color: c.muted)),
                  )
                else if (reorder != null)
                  ReorderableListView(
                    shrinkWrap: true,
                    buildDefaultDragHandles: false,
                    physics: const NeverScrollableScrollPhysics(),
                    onReorder: (oldIndex, newIndex) {
                      final target = newIndex > oldIndex ? newIndex - 1 : newIndex;
                      reorder(oldIndex, target);
                    },
                    children: [
                      for (var i = 0; i < items.length; i++)
                        KeyedSubtree(key: ValueKey('row-${items[i]}'), child: _row(context, items[i], index: i)),
                    ],
                  )
                else
                  for (final name in items) _row(context, name),
                if (onAdd != null)
                  ListTile(
                    key: const ValueKey('manage-add'),
                    leading: Icon(Icons.add, color: c.sageDark),
                    title: Text(addLabel, style: TextStyle(color: c.sageDark, fontWeight: FontWeight.w600)),
                    onTap: () async {
                      final name = await promptText(context, title: addTitle, label: 'Nom');
                      if (name != null) await onAdd!(name);
                    },
                  ),
              ],
            ),
          ),
          if (footer != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(footer!, style: TextStyle(fontSize: 13, color: c.muted)),
            ),
        ],
      ),
    );
  }
}

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});

  Future<void> _delete(BuildContext context, AppController controller, String name) async {
    final others = controller.library.categories.where((x) => x != name).toList();
    if (others.isEmpty) return;
    final used = controller.library.recipes.where((r) => r.category == name).length;
    String? destination = others.first;
    if (used > 0) {
      destination = await chooseOption(
        context,
        title: 'Déplacer les recettes vers…',
        message: '« $name » contient $used recette${used > 1 ? 's' : ''}.',
        options: others,
      );
    }
    if (destination == null) return;
    await controller.deleteCategory(name, moveTo: destination);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final library = controller.library;
    return _ManageList(
      title: 'Catégories',
      items: library.categories,
      countOf: (n) => library.recipes.where((r) => r.category == n).length,
      canDelete: library.categories.length > 1,
      addLabel: 'Ajouter une catégorie',
      addTitle: 'Nouvelle catégorie',
      onAdd: controller.addCategory,
      onRename: controller.renameCategory,
      onDelete: (context, name) => _delete(context, controller, name),
      onReorder: controller.moveCategory,
      footer: 'Glisse une catégorie pour changer son ordre : il est utilisé dans le sommaire des recueils PDF.',
    );
  }
}

class ServingUnitsPage extends StatelessWidget {
  const ServingUnitsPage({super.key});

  Future<void> _delete(BuildContext context, AppController controller, String name) async {
    final others = controller.library.servingUnits.where((x) => x != name).toList();
    if (others.isEmpty) return;
    final used = controller.library.recipes.where((r) => r.servingsUnit == name).length;
    String? destination = others.first;
    if (used > 0) {
      destination = await chooseOption(
        context,
        title: 'Déplacer les recettes vers…',
        message: '« $name » est utilisée par $used recette${used > 1 ? 's' : ''}.',
        options: others,
      );
    }
    if (destination == null) return;
    await controller.deleteServingUnit(name, moveTo: destination);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final library = controller.library;
    return _ManageList(
      title: 'Unités de portions',
      items: library.servingUnits,
      countOf: (n) => library.recipes.where((r) => r.servingsUnit == n).length,
      canDelete: library.servingUnits.length > 1,
      addLabel: 'Ajouter une unité',
      addTitle: 'Nouvelle unité',
      onAdd: controller.addServingUnit,
      onRename: controller.renameServingUnit,
      onDelete: (context, name) => _delete(context, controller, name),
      footer: 'Écris les unités au singulier (personne, part, biscuit…) : un « s » est ajouté automatiquement au pluriel.',
    );
  }
}

class TagsPage extends StatelessWidget {
  const TagsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final library = controller.library;
    return _ManageList(
      title: 'Étiquettes',
      items: library.allTags,
      countOf: (n) => library.recipes.where((r) => r.tags.contains(n)).length,
      canDelete: true,
      onRename: controller.renameTag,
      onDelete: (context, name) async {
        final n = library.recipes.where((r) => r.tags.contains(name)).length;
        final ok = await confirmAction(
          context,
          title: 'Supprimer l’étiquette ?',
          message: '« $name » sera retirée de $n recette${n > 1 ? 's' : ''}.',
        );
        if (ok) await controller.deleteTag(name);
      },
      footer: 'Les étiquettes se créent depuis le formulaire d’une recette.',
    );
  }
}
