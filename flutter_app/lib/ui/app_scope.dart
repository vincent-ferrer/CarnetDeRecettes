import 'package:material_ui/material_ui.dart';

import '../app/app_controller.dart';

/// Donne accès au contrôleur d'application à tous les écrans, et les
/// reconstruit automatiquement quand les données changent.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable dans l\'arbre des widgets');
    return scope!.notifier!;
  }
}
