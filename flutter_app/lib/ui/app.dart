import 'package:material_ui/material_ui.dart';

import '../app/app_controller.dart';
import '../app/timer_service.dart';
import '../domain/settings.dart';
import '../services/app_info.dart';
import '../services/file_service.dart';
import '../services/pdf_service.dart';
import '../services/photo_service.dart';
import '../services/screen_awake.dart';
import 'app_scope.dart';
import 'home_page.dart';
import 'pdf_preview_page.dart';
import 'theme.dart';

class CarnetApp extends StatefulWidget {
  const CarnetApp({
    super.key,
    required this.controller,
    this.photoService = const UnavailablePhotoService(),
    this.screenAwake = const NoScreenAwake(),
    this.files = const UnavailableFileService(),
    this.appInfo = const UnknownAppInfo(),
    this.pdfService,
    this.pdfPresenter = const PreviewPdfPresenter(),
    this.timers,
  });

  final AppController controller;
  final PhotoService photoService;
  final ScreenAwake screenAwake;
  final FileService files;
  final AppInfo appInfo;

  /// Fabrication des PDF ; la version qui charge les polices de l'application par défaut.
  final PdfService? pdfService;
  final PdfPresenter pdfPresenter;

  /// Minuteurs ; créés automatiquement si non fournis.
  final TimerService? timers;

  @override
  State<CarnetApp> createState() => _CarnetAppState();
}

class _CarnetAppState extends State<CarnetApp> {
  late final TimerService _timers = widget.timers ?? TimerService();
  late final PdfService _pdfService = widget.pdfService ?? AssetPdfService();

  @override
  void dispose() {
    if (widget.timers == null) _timers.dispose();
    super.dispose();
  }

  ThemeMode _mode(AppearanceMode m) => switch (m) {
        AppearanceMode.auto => ThemeMode.system,
        AppearanceMode.light => ThemeMode.light,
        AppearanceMode.dark => ThemeMode.dark,
      };

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: widget.controller,
      photos: widget.photoService,
      screenAwake: widget.screenAwake,
      timers: _timers,
      files: widget.files,
      appInfo: widget.appInfo,
      pdfService: _pdfService,
      pdfPresenter: widget.pdfPresenter,
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => MaterialApp(
          title: 'Carnet de recettes',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: _mode(widget.controller.settings.appearance),
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const HomePage(),
        ),
      ),
    );
  }
}
