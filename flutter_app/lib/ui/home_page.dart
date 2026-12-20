import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'glass.dart';
import 'recipe_edit_page.dart';
import 'recipe_list_page.dart';
import 'theme.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final c = AppColors.of(context);
    return Scaffold(
      extendBody: true,
      body: Column(
        children: [
          if (controller.writesBlocked)
            SafeArea(
              bottom: false,
              child: Container(
                width: double.infinity,
                color: c.clay.withAlpha(60),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(controller.loadProblem ?? '', style: TextStyle(color: c.ink)),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: controller.startFresh,
                      child: const Text('Repartir d’une bibliothèque vide'),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: const [
                RecipeListPage(favoritesOnly: false),
                RecipeListPage(favoritesOnly: true),
                _SettingsPlaceholder(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _index == 2
          ? null
          : FloatingActionButton(
              key: const ValueKey('add-recipe'),
              tooltip: 'Ajouter une recette',
              backgroundColor: c.sage,
              foregroundColor: c.onSage,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<String>(fullscreenDialog: true, builder: (_) => const RecipeEditPage()),
                );
              },
              child: const Icon(Icons.add),
            ),
      bottomNavigationBar: _GlassNavBar(
        index: _index,
        onChanged: (i) => setState(() => _index = i),
      ),
    );
  }
}

class _SettingsPlaceholder extends StatelessWidget {
  const _SettingsPlaceholder();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Text(
          'Les réglages arrivent à l’étape suivante.',
          style: TextStyle(color: AppColors.of(context).muted),
        ),
      ),
    );
  }
}

class _GlassNavBar extends StatelessWidget {
  const _GlassNavBar({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.menu_book_outlined, 'Recettes'),
      (Icons.star_border, 'Favoris'),
      (Icons.settings_outlined, 'Réglages'),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: GlassCard(
          radius: 33,
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _NavItem(
                    icon: items[i].$1,
                    label: items[i].$2,
                    selected: i == index,
                    onTap: () => onChanged(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final color = selected ? c.sageDark : c.muted;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(27),
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: selected ? c.sage.withAlpha(41) : null,
            borderRadius: BorderRadius.circular(27),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 22),
              Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
            ],
          ),
        ),
      ),
    );
  }
}
