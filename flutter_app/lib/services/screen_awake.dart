import 'package:wakelock_plus/wakelock_plus.dart';

/// Maintien de l'écran allumé (mode cuisine). Isolé pour pouvoir être remplacé dans les tests.
abstract class ScreenAwake {
  Future<void> enable();
  Future<void> disable();
}

class WakelockScreenAwake implements ScreenAwake {
  const WakelockScreenAwake();

  @override
  Future<void> enable() => WakelockPlus.enable();

  @override
  Future<void> disable() => WakelockPlus.disable();
}

class NoScreenAwake implements ScreenAwake {
  const NoScreenAwake();

  @override
  Future<void> enable() async {}

  @override
  Future<void> disable() async {}
}
