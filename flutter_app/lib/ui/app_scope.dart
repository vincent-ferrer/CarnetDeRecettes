import 'package:material_ui/material_ui.dart';

import '../app/app_controller.dart';
import '../services/photo_service.dart';

/// Donne accès au contrôleur d'application et au service de photos à tous les
/// écrans, et les reconstruit automatiquement quand les données changent.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required this.photos,
    required super.child,
  }) : super(notifier: controller);

  final PhotoService photos;

  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable dans l\'arbre des widgets');
    return scope!.notifier!;
  }

  static PhotoService photosOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable dans l\'arbre des widgets');
    return scope!.photos;
  }
}
