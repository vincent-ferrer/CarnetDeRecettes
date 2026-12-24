import 'package:material_ui/material_ui.dart';

import '../app/app_controller.dart';
import '../app/timer_service.dart';
import '../services/app_info.dart';
import '../services/file_service.dart';
import '../services/pdf_service.dart';
import '../services/photo_service.dart';
import '../services/screen_awake.dart';
import 'pdf_preview_page.dart';

/// Donne accès au contrôleur d'application et au service de photos à tous les
/// écrans, et les reconstruit automatiquement quand les données changent.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required this.photos,
    required this.screenAwake,
    required this.timers,
    required this.files,
    required this.appInfo,
    required this.pdfService,
    required this.pdfPresenter,
    required super.child,
  }) : super(notifier: controller);

  final PhotoService photos;
  final ScreenAwake screenAwake;
  final TimerService timers;
  final FileService files;
  final AppInfo appInfo;
  final PdfService pdfService;
  final PdfPresenter pdfPresenter;

  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable dans l\'arbre des widgets');
    return scope!.notifier!;
  }

  static PdfService pdfServiceOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable dans l\'arbre des widgets');
    return scope!.pdfService;
  }

  static PdfPresenter pdfPresenterOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable dans l\'arbre des widgets');
    return scope!.pdfPresenter;
  }

  static FileService filesOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable dans l\'arbre des widgets');
    return scope!.files;
  }

  static AppInfo appInfoOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable dans l\'arbre des widgets');
    return scope!.appInfo;
  }

  static ScreenAwake awakeOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable dans l\'arbre des widgets');
    return scope!.screenAwake;
  }

  static TimerService timersOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable dans l\'arbre des widgets');
    return scope!.timers;
  }

  static PhotoService photosOf(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope introuvable dans l\'arbre des widgets');
    return scope!.photos;
  }
}
