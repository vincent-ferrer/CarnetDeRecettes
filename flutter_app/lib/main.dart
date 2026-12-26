import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'app/app_controller.dart';
import 'app/timer_service.dart';
import 'services/app_info.dart';
import 'services/file_service.dart';
import 'services/local_notifications.dart';
import 'services/photo_service.dart';
import 'services/screen_awake.dart';
import 'storage/file_storage.dart';
import 'ui/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final docs = await getApplicationDocumentsDirectory();
  final controller = AppController(
    FileStorage(Directory('${docs.path}${Platform.pathSeparator}Carnet')),
  );
  await controller.load();
  runApp(CarnetApp(
    controller: controller,
    photoService: ImagePickerPhotoService(),
    screenAwake: const WakelockScreenAwake(),
    timers: TimerService(notifier: createTimerNotifier()),
    files: const FilePickerFileService(),
    appInfo: const PackageAppInfo(),
  ));
}
