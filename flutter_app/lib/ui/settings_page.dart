import 'package:material_ui/material_ui.dart';

import '../domain/settings.dart';
import '../services/app_info.dart';
import 'app_scope.dart';
import 'backup_flow.dart';
import 'glass.dart';
import 'manage_pages.dart';
import 'theme.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Future<AppVersion>? _version;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _version ??= AppScope.appInfoOf(context).version();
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
          GlassCard(padding: EdgeInsets.zero, child: child),
        ],
      ),
    );
  }

  Widget _link(BuildContext context, {required Key key, required String title, required Widget page}) {
    return ListTile(
      key: key,
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final c = AppColors.of(context);
    final settings = controller.settings;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
        children: [
          Text('Réglages', style: serifStyle(context, 32)),
          _section(
            context,
            'Apparence',
            Padding(
              padding: const EdgeInsets.all(8),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<AppearanceMode>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: AppearanceMode.auto, label: Text('Automatique')),
                    ButtonSegment(value: AppearanceMode.light, label: Text('Clair')),
                    ButtonSegment(value: AppearanceMode.dark, label: Text('Sombre')),
                  ],
                  selected: {settings.appearance},
                  onSelectionChanged: (s) => controller.updateSettings(settings.copyWith(appearance: s.first)),
                ),
              ),
            ),
          ),
          _section(
            context,
            'Organisation',
            Column(
              children: [
                _link(context, key: const ValueKey('open-categories'), title: 'Catégories', page: const CategoriesPage()),
                _link(context, key: const ValueKey('open-tags'), title: 'Étiquettes', page: const TagsPage()),
                _link(context, key: const ValueKey('open-units'), title: 'Unités de portions', page: const ServingUnitsPage()),
              ],
            ),
          ),
          _section(
            context,
            'Sauvegarde',
            Column(
              children: [
                ListTile(
                  key: const ValueKey('export-backup'),
                  leading: Icon(Icons.upload_file, color: c.sageDark),
                  title: const Text('Exporter une sauvegarde'),
                  subtitle: Text('Un fichier avec toutes tes recettes et photos', style: TextStyle(color: c.muted)),
                  onTap: () => runExport(context),
                ),
                ListTile(
                  key: const ValueKey('import-backup'),
                  leading: Icon(Icons.download, color: c.sageDark),
                  title: const Text('Importer une sauvegarde'),
                  subtitle: Text('Depuis un fichier exporté par l’application', style: TextStyle(color: c.muted)),
                  onTap: () => runImport(context),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Text(
                    'Le fichier exporté peut être réimporté tel quel, par exemple sur un nouvel appareil. Fais des sauvegardes régulières.',
                    style: TextStyle(fontSize: 13, color: c.muted),
                  ),
                ),
              ],
            ),
          ),
          _section(
            context,
            'À propos',
            ListTile(
              title: const Text('Version'),
              trailing: FutureBuilder<AppVersion>(
                future: _version,
                builder: (context, snapshot) => Text(
                  snapshot.data?.label ?? '…',
                  key: const ValueKey('app-version'),
                  style: TextStyle(color: c.muted),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
