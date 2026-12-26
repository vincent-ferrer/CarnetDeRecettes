import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../app/timer_service.dart';

/// Identifiant numérique stable d'une notification à partir de l'identifiant du minuteur.
int notificationIdFor(String id) {
  var h = 17;
  for (final unit in id.codeUnits) {
    h = (h * 31 + unit) & 0x7fffffff;
  }
  return h;
}

/// Notification système à la fin d'un minuteur : l'application peut être en
/// arrière-plan ou l'écran verrouillé (Android, iOS, macOS).
class LocalNotificationsTimerNotifier implements TimerNotifier {
  LocalNotificationsTimerNotifier({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _initialized;
  bool _permissionAsked = false;

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'minuteurs',
      'Minuteurs',
      channelDescription: 'Fin des minuteurs du mode cuisine',
      importance: Importance.max,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true, presentBadge: false),
    macOS: DarwinNotificationDetails(presentAlert: true, presentSound: true, presentBadge: false),
  );

  Future<void> _ensureInitialized() => _initialized ??= _initialize();

  Future<void> _initialize() async {
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: darwin,
        macOS: darwin,
      ),
    );
  }

  /// La permission est demandée au premier minuteur lancé, pas au démarrage.
  Future<void> _askPermissionOnce() async {
    if (_permissionAsked) return;
    _permissionAsked = true;
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: false, sound: true);
    await _plugin
        .resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: false, sound: true);
  }

  @override
  Future<void> schedule({
    required String id,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    await _ensureInitialized();
    await _askPermissionOnce();
    await _plugin.zonedSchedule(
      id: notificationIdFor(id),
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancel(String id) async {
    await _ensureInitialized();
    await _plugin.cancel(id: notificationIdFor(id));
  }
}

/// Notifications système là où elles sont fiables ; ailleurs (Windows, Web, Linux),
/// le décompte reste visible dans l'application.
TimerNotifier createTimerNotifier() {
  if (kIsWeb) return const NoopTimerNotifier();
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
    case TargetPlatform.iOS:
    case TargetPlatform.macOS:
      return LocalNotificationsTimerNotifier();
    case TargetPlatform.windows:
    case TargetPlatform.linux:
    case TargetPlatform.fuchsia:
      return const NoopTimerNotifier();
  }
}
