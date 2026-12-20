import 'package:material_ui/material_ui.dart';

import '../app/app_controller.dart';
import '../services/photo_service.dart';
import 'app_scope.dart';
import 'home_page.dart';
import 'theme.dart';

class CarnetApp extends StatelessWidget {
  const CarnetApp({
    super.key,
    required this.controller,
    this.photoService = const UnavailablePhotoService(),
    this.themeMode = ThemeMode.system,
  });

  final AppController controller;
  final PhotoService photoService;
  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      photos: photoService,
      child: MaterialApp(
        title: 'Carnet de recettes',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: themeMode,
        locale: const Locale('fr'),
        supportedLocales: const [Locale('fr'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const HomePage(),
      ),
    );
  }
}
