import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../app/app_controller.dart';
import '../domain/models.dart';
import '../domain/text_utils.dart';
import '../domain/uuid.dart';
import 'app_scope.dart';
import 'dialogs.dart';
import 'glass.dart';
import 'number_stepper.dart';
import 'theme.dart';

/// Unités proposées pour les ingrédients (mêmes que la version Swift).
const List<String> kIngredientUnits = [
  '', 'g', 'kg', 'ml', 'cl', 'l', 'c. à café', 'c. à soupe', 'tasse', 'pincée',
  'gousse(s)', 'tranche(s)', 'pièce(s)', 'bouquet', 'sachet',
];

class _IngredientDraft {
  _IngredientDraft(Ingredient i)
      : id = i.id,
        unit = i.unit,
        quantity = TextEditingController(text: i.quantity),
        name = TextEditingController(text: i.name);

  final String id;
  String unit;
  final TextEditingController quantity;
  final TextEditingController name;

  void dispose() {
    quantity.dispose();
    name.dispose();
  }
}

class _StepDraft {
  _StepDraft(RecipeStep s)
      : id = s.id,
        timerMinutes = s.timerMinutes,
        text = TextEditingController(text: s.text);

  final String id;
  int? timerMinutes;
  final TextEditingController text;

  void dispose() => text.dispose();
}

/// Création (`recipe == null`) ou modification d'une recette.
class RecipeEditPage extends StatefulWidget {
  const RecipeEditPage({super.key, this.recipe});

  final Recipe? recipe;

  @override
  State<RecipeEditPage> createState() => _RecipeEditPageState();
}

class _RecipeEditPageState extends State<RecipeEditPage> {
  late final Recipe _original = widget.recipe ?? Recipe.blank();
  late final TextEditingController _title = TextEditingController(text: _original.title);
  late final TextEditingController _notes = TextEditingController(text: _original.notes);
  final TextEditingController _tagInput = TextEditingController();
  late String _category = _original.category;
  late String _servingsUnit = _original.servingsUnit;
  late int _servings = _original.servings;
  late int _prep = _original.prepMinutes;
  late int _cook = _original.cookMinutes;
  late final List<String> _tags = List<String>.of(_original.tags);
  late final List<_IngredientDraft> _ingredients =
      _original.ingredients.map(_IngredientDraft.new).toList();
  late final List<_StepDraft> _steps = _original.steps.map(_StepDraft.new).toList();
  PhotoChange _photo = const PhotoChange.keep();
  Uint8List? _previewBytes;
  bool _photoRequested = false;
  bool _saving = false;

  bool get _isNew => widget.recipe == null;
  bool get _canSave => _title.text.trim().isNotEmpty && _category.isNotEmpty && !_saving;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_photoRequested) return;
    _photoRequested = true;
    final existing = widget.recipe;
    if (existing != null && existing.photoFile != null) {
      AppScope.of(context).photoBytes(existing).then((bytes) {
        if (mounted && _photo.action == PhotoAction.keep) setState(() => _previewBytes = bytes);
      });
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    _tagInput.dispose();
    for (final i in _ingredients) {
      i.dispose();
    }
    for (final s in _steps) {
      s.dispose();
    }
    super.dispose();
  }

  // MARK: Actions

  Future<void> _pickPhoto() async {
    final bytes = await AppScope.photosOf(context).pickPhoto();
    if (bytes != null && mounted) {
      setState(() {
        _photo = PhotoChange.set(bytes);
        _previewBytes = bytes;
      });
    }
  }

  Future<void> _newCategory() async {
    final controller = AppScope.of(context);
    final name = await promptText(
      context,
      title: 'Nouvelle catégorie',
      label: 'Nom de la catégorie',
    );
    if (name == null) return;
    await controller.addCategory(name);
    final existing = controller.library.categories.where((c) => folded(c) == folded(name));
    if (existing.isNotEmpty && mounted) setState(() => _category = existing.first);
  }

  Future<void> _newUnit() async {
    final controller = AppScope.of(context);
    final name = await promptText(
      context,
      title: 'Nouvelle unité de portions',
      label: 'Nom, au singulier (ex. : biscuit)',
    );
    if (name == null) return;
    await controller.addServingUnit(name);
    final existing = controller.library.servingUnits.where((u) => folded(u) == folded(name));
    if (existing.isNotEmpty && mounted) setState(() => _servingsUnit = existing.first);
  }

  void _addTag(String raw) {
    final t = raw.trim();
    if (t.isEmpty || _tags.contains(t)) return;
    setState(() {
      _tags.add(t);
      _tagInput.clear();
    });
  }

  Future<void> _save() async {
    if (!_canSave) return;
    final controller = AppScope.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    final recipe = Recipe(
      id: _original.id,
      modifiedAt: _original.modifiedAt,
      title: _title.text.trim(),
      category: _category,
      tags: List<String>.of(_tags),
      servings: _servings,
      servingsUnit: _servingsUnit,
      prepMinutes: _prep,
      cookMinutes: _cook,
      ingredients: [
        for (final i in _ingredients)
          if (i.name.text.trim().isNotEmpty)
            Ingredient(id: i.id, quantity: i.quantity.text.trim(), unit: i.unit, name: i.name.text.trim()),
      ],
      steps: [
        for (final s in _steps)
          if (s.text.text.trim().isNotEmpty)
            RecipeStep(id: s.id, text: s.text.text.trim(), timerMinutes: s.timerMinutes),
      ],
      notes: _notes.text,
      isFavorite: _original.isFavorite,
      photoFile: _original.photoFile,
    );
    await controller.upsert(recipe, photo: _photo);
    navigator.pop(recipe.id);
  }

  // MARK: Interface

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final c = AppColors.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
              child: Row(
                children: [
                  TextButton(
                    key: const ValueKey('cancel-edit'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Annuler'),
                  ),
                  Expanded(
                    child: Text(
                      _isNew ? 'Nouvelle recette' : 'Modifier la recette',
                      textAlign: TextAlign.center,
                      style: serifStyle(context, 18),
                    ),
                  ),
                  FilledButton(
                    key: const ValueKey('save-recipe'),
                    onPressed: _canSave ? _save : null,
                    child: const Text('Enregistrer'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _photoSection(c),
                    _section(context, 'Titre', _titleField()),
                    _section(context, 'Catégorie (obligatoire)', _categorySection(controller)),
                    _section(context, 'Portions', _servingsSection(controller)),
                    _section(context, 'Temps', _timesSection()),
                    _section(context, 'Ingrédients', _ingredientsSection(c)),
                    _section(context, 'Étapes', _stepsSection(c)),
                    _section(context, 'Étiquettes', _tagsSection(controller)),
                    _section(
                      context,
                      'Notes',
                      TextField(
                        key: const ValueKey('edit-notes'),
                        controller: _notes,
                        minLines: 3,
                        maxLines: 8,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Astuces, variantes, conservation…',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(BuildContext context, String title, Widget child) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title.toUpperCase(),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.muted, letterSpacing: 0.5),
            ),
          ),
          GlassCard(child: child),
        ],
      ),
    );
  }

  Widget _photoSection(AppColors c) {
    final bytes = _previewBytes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (bytes != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.memory(
                bytes,
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stack) => const SizedBox(height: 160),
              ),
            ),
          ),
        Row(
          children: [
            OutlinedButton.icon(
              key: const ValueKey('pick-photo'),
              onPressed: _pickPhoto,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(bytes == null ? 'Ajouter une photo' : 'Changer la photo'),
            ),
            if (bytes != null) ...[
              const SizedBox(width: 8),
              TextButton(
                key: const ValueKey('remove-photo'),
                onPressed: () => setState(() {
                  _photo = const PhotoChange.remove();
                  _previewBytes = null;
                }),
                child: Text('Retirer la photo', style: TextStyle(color: c.clay)),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _titleField() {
    return TextField(
      key: const ValueKey('edit-title'),
      controller: _title,
      textCapitalization: TextCapitalization.sentences,
      onChanged: (_) => setState(() {}),
      decoration: const InputDecoration(border: InputBorder.none, hintText: 'Titre de la recette'),
    );
  }

  Widget _categorySection(AppController controller) {
    final c = AppColors.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final cat in controller.library.categories)
          ChoiceChip(
            label: Text(cat),
            selected: _category == cat,
            showCheckmark: false,
            selectedColor: c.sage,
            labelStyle: TextStyle(color: _category == cat ? c.onSage : c.ink),
            onSelected: (_) => setState(() => _category = cat),
          ),
        ActionChip(
          key: const ValueKey('new-category'),
          avatar: const Icon(Icons.add, size: 16),
          label: const Text('Nouvelle catégorie'),
          onPressed: _newCategory,
        ),
      ],
    );
  }

  Widget _servingsSection(AppController controller) {
    final units = controller.library.servingUnits;
    final choices = units.contains(_servingsUnit) ? units : [...units, _servingsUnit];
    return Column(
      children: [
        NumberStepper(
          label: 'Quantité',
          keyPrefix: 'servings',
          value: _servings,
          min: 1,
          max: 999,
          onChanged: (v) => setState(() => _servings = v),
        ),
        Row(
          children: [
            const Expanded(child: Text('Unité')),
            DropdownButton<String>(
              key: const ValueKey('servings-unit'),
              value: _servingsUnit,
              items: [for (final u in choices) DropdownMenuItem<String>(value: u, child: Text(u))],
              onChanged: (v) => setState(() => _servingsUnit = v ?? _servingsUnit),
            ),
            TextButton(
              key: const ValueKey('new-unit'),
              onPressed: _newUnit,
              child: const Text('Nouvelle unité…'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _timesSection() {
    return Column(
      children: [
        NumberStepper(
          label: 'Préparation',
          keyPrefix: 'prep',
          value: _prep,
          max: 1440,
          step: 5,
          suffix: 'min',
          onChanged: (v) => setState(() => _prep = v),
        ),
        NumberStepper(
          label: 'Cuisson',
          keyPrefix: 'cook',
          value: _cook,
          max: 1440,
          step: 5,
          suffix: 'min',
          onChanged: (v) => setState(() => _cook = v),
        ),
      ],
    );
  }

  Widget _ingredientsSection(AppColors c) {
    return Column(
      children: [
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: _ingredients.length,
          onReorder: (oldIndex, newIndex) {
            setState(() {
              if (newIndex > oldIndex) newIndex -= 1;
              final moved = _ingredients.removeAt(oldIndex);
              _ingredients.insert(newIndex, moved);
            });
          },
          itemBuilder: (context, i) {
            final d = _ingredients[i];
            final units = kIngredientUnits.contains(d.unit) ? kIngredientUnits : [...kIngredientUnits, d.unit];
            return Row(
              key: ValueKey(d.id),
              children: [
                ReorderableDragStartListener(
                  index: i,
                  child: Icon(Icons.drag_handle, color: c.muted),
                ),
                const SizedBox(width: 6),
                SizedBox(
                  width: 60,
                  child: TextField(
                    key: ValueKey('ingredient-qty-$i'),
                    controller: d.quantity,
                    keyboardType: TextInputType.text,
                    decoration: const InputDecoration(isDense: true, hintText: 'Qté'),
                  ),
                ),
                const SizedBox(width: 6),
                DropdownButton<String>(
                  key: ValueKey('ingredient-unit-$i'),
                  value: d.unit,
                  isDense: true,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final u in units)
                      DropdownMenuItem<String>(value: u, child: Text(u.isEmpty ? '—' : u)),
                  ],
                  onChanged: (v) => setState(() => d.unit = v ?? ''),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    key: ValueKey('ingredient-name-$i'),
                    controller: d.name,
                    decoration: const InputDecoration(isDense: true, hintText: 'Ingrédient'),
                  ),
                ),
                IconButton(
                  key: ValueKey('ingredient-delete-$i'),
                  tooltip: 'Supprimer l’ingrédient',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _ingredients.removeAt(i).dispose()),
                ),
              ],
            );
          },
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('add-ingredient'),
            onPressed: () => setState(() => _ingredients.add(_IngredientDraft(Ingredient(id: newUuid())))),
            icon: const Icon(Icons.add),
            label: const Text('Ajouter un ingrédient'),
          ),
        ),
      ],
    );
  }

  Widget _stepsSection(AppColors c) {
    return Column(
      children: [
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: _steps.length,
          onReorder: (oldIndex, newIndex) {
            setState(() {
              if (newIndex > oldIndex) newIndex -= 1;
              final moved = _steps.removeAt(oldIndex);
              _steps.insert(newIndex, moved);
            });
          },
          itemBuilder: (context, i) {
            final d = _steps[i];
            final minutes = d.timerMinutes;
            return Padding(
              key: ValueKey(d.id),
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ReorderableDragStartListener(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Icon(Icons.drag_handle, color: c.muted),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          key: ValueKey('step-text-$i'),
                          controller: d.text,
                          minLines: 1,
                          maxLines: 6,
                          decoration: InputDecoration(isDense: true, hintText: 'Étape ${i + 1}'),
                        ),
                        if (minutes == null)
                          TextButton.icon(
                            key: ValueKey('step-timer-add-$i'),
                            onPressed: () => setState(() => d.timerMinutes = 10),
                            icon: const Icon(Icons.timer_outlined, size: 18),
                            label: const Text('Ajouter un minuteur'),
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                child: NumberStepper(
                                  label: 'Minuteur',
                                  keyPrefix: 'step-timer-$i',
                                  value: minutes,
                                  min: 1,
                                  max: 1440,
                                  suffix: 'min',
                                  onChanged: (v) => setState(() => d.timerMinutes = v),
                                ),
                              ),
                              IconButton(
                                key: ValueKey('step-timer-remove-$i'),
                                tooltip: 'Retirer le minuteur',
                                icon: const Icon(Icons.timer_off_outlined),
                                onPressed: () => setState(() => d.timerMinutes = null),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: ValueKey('step-delete-$i'),
                    tooltip: 'Supprimer l’étape',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _steps.removeAt(i).dispose()),
                  ),
                ],
              ),
            );
          },
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('add-step'),
            onPressed: () => setState(() => _steps.add(_StepDraft(RecipeStep(id: newUuid())))),
            icon: const Icon(Icons.add),
            label: const Text('Ajouter une étape'),
          ),
        ),
      ],
    );
  }

  Widget _tagsSection(AppController controller) {
    final suggestions = controller.library.allTags.where((t) => !_tags.contains(t)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_tags.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final t in _tags)
                InputChip(
                  label: Text(t),
                  onDeleted: () => setState(() => _tags.remove(t)),
                ),
            ],
          ),
        Row(
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('tag-input'),
                controller: _tagInput,
                onSubmitted: _addTag,
                decoration: const InputDecoration(isDense: true, hintText: 'Nouvelle étiquette'),
              ),
            ),
            IconButton(
              key: const ValueKey('tag-add'),
              tooltip: 'Ajouter l’étiquette',
              icon: const Icon(Icons.add),
              onPressed: () => _addTag(_tagInput.text),
            ),
          ],
        ),
        if (suggestions.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final t in suggestions)
                ActionChip(label: Text(t), onPressed: () => _addTag(t)),
            ],
          ),
      ],
    );
  }
}
