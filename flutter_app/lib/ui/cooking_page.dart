import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/timer_service.dart';
import '../domain/models.dart';
import '../domain/quantity.dart';
import '../domain/recipe_format.dart';
import '../services/screen_awake.dart';
import 'app_scope.dart';
import 'glass.dart';
import 'theme.dart';

/// Mode cuisine : une étape à la fois, texte agrandi, écran toujours allumé,
/// minuteurs, liste d'ingrédients à cocher avec recalcul des portions.
class CookingPage extends StatefulWidget {
  const CookingPage({super.key, required this.recipeId, this.initialServings});

  final String recipeId;
  final int? initialServings;

  @override
  State<CookingPage> createState() => _CookingPageState();
}

class _CookingPageState extends State<CookingPage> {
  final PageController _pages = PageController();
  final Set<String> _checked = {};
  ScreenAwake? _awake;
  bool _started = false;
  int _index = 0;
  int _servings = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _awake = AppScope.awakeOf(context);
    unawaited(_awake!.enable());
    final recipe = AppScope.of(context).recipeById(widget.recipeId);
    _servings = widget.initialServings ?? recipe?.servings ?? 4;
  }

  @override
  void dispose() {
    final awake = _awake;
    if (awake != null) unawaited(awake.disable());
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int i) {
    _pages.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeInOut);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final recipe = controller.recipeById(widget.recipeId);
    if (recipe == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
      return const Scaffold(body: SizedBox.shrink());
    }
    final c = AppColors.of(context);
    final steps = recipe.steps;
    final textSize = controller.settings.cookingTextSize;
    final isLast = _index >= steps.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              _topBar(context, recipe),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var i = 0; i < steps.length; i++)
                    Expanded(
                      child: Container(
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: i <= _index ? c.sage : c.muted.withAlpha(77),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: steps.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.format_list_numbered, size: 40, color: c.muted),
                            const SizedBox(height: 8),
                            Text('Aucune étape', style: serifStyle(context, 18)),
                          ],
                        ),
                      )
                    : PageView.builder(
                        controller: _pages,
                        itemCount: steps.length,
                        onPageChanged: (i) => setState(() => _index = i),
                        itemBuilder: (context, i) => _stepPage(context, recipe, steps[i], i, textSize),
                      ),
              ),
              _TimersList(timers: AppScope.timersOf(context)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const ValueKey('previous-step'),
                      onPressed: _index == 0 ? null : () => _goTo(_index - 1),
                      child: const Text('Précédent'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.outlined(
                    key: const ValueKey('open-ingredients'),
                    tooltip: 'Ingrédients',
                    icon: const Icon(Icons.checklist),
                    onPressed: () => _showIngredients(recipe),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('next-step'),
                      onPressed: () {
                        if (isLast) {
                          Navigator.of(context).pop();
                        } else {
                          _goTo(_index + 1);
                        }
                      },
                      child: Text(isLast ? 'Terminer' : 'Suivant'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context, Recipe recipe) {
    final controller = AppScope.of(context);
    final c = AppColors.of(context);
    final settings = controller.settings;
    return Row(
      children: [
        IconButton(
          key: const ValueKey('close-cooking'),
          tooltip: 'Fermer le mode cuisine',
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        Expanded(
          child: Text(
            recipe.steps.isEmpty ? recipe.title : 'Étape ${_index + 1} sur ${recipe.steps.length}',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w600, color: c.ink),
          ),
        ),
        PopupMenuButton<String>(
          key: const ValueKey('text-size-menu'),
          tooltip: 'Taille du texte',
          icon: const Icon(Icons.text_fields),
          onSelected: (v) {
            final delta = v == 'bigger' ? 2.0 : -2.0;
            controller.updateSettings(settings.copyWith(cookingTextSize: settings.cookingTextSize + delta));
          },
          itemBuilder: (context) => const [
            PopupMenuItem<String>(value: 'bigger', child: Text('Texte plus grand')),
            PopupMenuItem<String>(value: 'smaller', child: Text('Texte plus petit')),
          ],
        ),
      ],
    );
  }

  Widget _stepPage(BuildContext context, Recipe recipe, RecipeStep step, int i, double textSize) {
    final c = AppColors.of(context);
    final minutes = step.timerMinutes;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ÉTAPE ${i + 1}',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.sageDark),
          ),
          const SizedBox(height: 16),
          Text(step.text, style: serifStyle(context, textSize)),
          if (minutes != null) ...[
            const SizedBox(height: 20),
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Minuteur de l’étape', style: TextStyle(fontSize: 13, color: c.muted)),
                        const SizedBox(height: 2),
                        Text(
                          durationText(minutes),
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: c.clay),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    key: ValueKey('start-timer-$i'),
                    onPressed: () => AppScope.timersOf(context).start(
                      label: '${recipe.title} · étape ${i + 1}',
                      seconds: minutes * 60,
                    ),
                    child: const Text('Lancer'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showIngredients(Recipe recipe) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) {
          final c = AppColors.of(sheetContext);
          final factor = recipe.servings > 0 ? _servings / recipe.servings : 1.0;
          final unit = ServingUnit.label(recipe.servingsUnit, _servings);
          void change(VoidCallback f) {
            setState(f);
            setSheet(() {});
          }

          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(sheetContext).size.height * 0.8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(child: Text('Ingrédients', style: serifStyle(sheetContext, 20))),
                        TextButton(
                          key: const ValueKey('close-ingredients'),
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          child: const Text('Fermer'),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Expanded(child: Text('Pour $_servings $unit', style: TextStyle(color: c.ink))),
                        IconButton(
                          key: const ValueKey('cook-servings-minus'),
                          tooltip: 'Une portion de moins',
                          icon: const Icon(Icons.remove),
                          onPressed: _servings > 1 ? () => change(() => _servings -= 1) : null,
                        ),
                        IconButton(
                          key: const ValueKey('cook-servings-plus'),
                          tooltip: 'Une portion de plus',
                          icon: const Icon(Icons.add),
                          onPressed: _servings < 999 ? () => change(() => _servings += 1) : null,
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        for (final ing in recipe.ingredients)
                          InkWell(
                            key: ValueKey('ingredient-${ing.id}'),
                            onTap: () => change(() {
                              if (!_checked.remove(ing.id)) _checked.add(ing.id);
                            }),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Icon(
                                    _checked.contains(ing.id) ? Icons.check_circle : Icons.radio_button_unchecked,
                                    color: c.sage,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      ing.name,
                                      style: TextStyle(
                                        color: c.ink,
                                        decoration: _checked.contains(ing.id) ? TextDecoration.lineThrough : null,
                                      ),
                                    ),
                                  ),
                                  Text(ing.display(factor: factor), style: TextStyle(color: c.muted)),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Liste des minuteurs en cours, mise à jour chaque seconde.
class _TimersList extends StatelessWidget {
  const _TimersList({required this.timers});

  final TimerService timers;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: timers,
      builder: (context, _) {
        final list = timers.timers;
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(
          children: [
            for (final t in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _TimerRow(service: timers, timer: t),
              ),
          ],
        );
      },
    );
  }
}

class _TimerRow extends StatefulWidget {
  const _TimerRow({required this.service, required this.timer});

  final TimerService service;
  final RunningTimer timer;

  @override
  State<_TimerRow> createState() => _TimerRowState();
}

class _TimerRowState extends State<_TimerRow> {
  Timer? _ticker;
  bool _alerted = false;

  /// Signal sonore et vibration quand le minuteur arrive à échéance avec l'application
  /// ouverte (hors de l'application, c'est la notification système qui prévient).
  Future<void> _alert() async {
    try {
      await SystemSound.play(SystemSoundType.alert);
      await HapticFeedback.heavyImpact();
    } on Exception {
      // Pas de signal disponible sur cette plateforme : le décompte « Terminé » suffit.
    }
  }

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final remaining = widget.service.remainingSeconds(widget.timer);
    if (remaining == 0 && !_alerted) {
      _alerted = true;
      unawaited(_alert());
    }
    return GlassCard(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              widget.timer.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: c.ink),
            ),
          ),
          Text(
            remaining == 0 ? 'Terminé' : formatClock(remaining),
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: remaining == 0 ? c.sageDark : c.clay,
            ),
          ),
          IconButton(
            tooltip: 'Arrêter le minuteur',
            icon: Icon(Icons.cancel, color: c.muted),
            onPressed: () => widget.service.cancel(widget.timer.id),
          ),
        ],
      ),
    );
  }
}
