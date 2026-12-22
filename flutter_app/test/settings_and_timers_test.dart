import 'package:carnet_de_recettes/app/app_controller.dart';
import 'package:carnet_de_recettes/app/timer_service.dart';
import 'package:carnet_de_recettes/domain/settings.dart';
import 'package:carnet_de_recettes/storage/storage.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeNotifier implements TimerNotifier {
  final List<String> scheduled = [];
  final List<String> cancelled = [];
  final List<DateTime> times = [];

  @override
  Future<void> schedule({required String id, required DateTime at, required String title, required String body}) async {
    scheduled.add('$id|$title|$body');
    times.add(at);
  }

  @override
  Future<void> cancel(String id) async {
    cancelled.add(id);
  }
}

void main() {
  group('AppSettings', () {
    test('valeurs par défaut', () {
      const s = AppSettings();
      expect(s.appearance, AppearanceMode.auto);
      expect(s.cookingTextSize, 26);
    });

    test('lecture tolérante', () {
      final s = AppSettings.fromJson({'appearance': 'dark', 'cookingTextSize': 100});
      expect(s.appearance, AppearanceMode.dark);
      expect(s.cookingTextSize, 40);
      final bad = AppSettings.fromJson({'appearance': 'bizarre', 'cookingTextSize': 'grand'});
      expect(bad.appearance, AppearanceMode.auto);
      expect(bad.cookingTextSize, 26);
    });

    test('taille du texte bornée entre 18 et 40', () {
      expect(const AppSettings().copyWith(cookingTextSize: 5).cookingTextSize, 18);
      expect(const AppSettings().copyWith(cookingTextSize: 99).cookingTextSize, 40);
    });

    test('aller-retour JSON', () {
      final s = const AppSettings().copyWith(appearance: AppearanceMode.light, cookingTextSize: 30);
      final back = AppSettings.fromJson(s.toJson());
      expect(back.appearance, AppearanceMode.light);
      expect(back.cookingTextSize, 30);
    });

    test('les réglages sont enregistrés et relus par le contrôleur', () async {
      final storage = MemoryStorage();
      final c = AppController(storage);
      await c.load();
      await c.updateSettings(c.settings.copyWith(appearance: AppearanceMode.dark, cookingTextSize: 32));
      final c2 = AppController(storage);
      await c2.load();
      expect(c2.settings.appearance, AppearanceMode.dark);
      expect(c2.settings.cookingTextSize, 32);
    });

    test('réglages illisibles : valeurs par défaut', () async {
      final storage = MemoryStorage()..settings = 'pas du json';
      final c = AppController(storage);
      await c.load();
      expect(c.settings.appearance, AppearanceMode.auto);
      expect(c.writesBlocked, isFalse);
    });
  });

  group('TimerService', () {
    test('démarrer, décompter, arrêter', () {
      var now = DateTime.utc(2026, 12, 21, 12);
      final notifier = FakeNotifier();
      final service = TimerService(now: () => now, notifier: notifier);
      final t = service.start(label: 'Four', seconds: 90);
      expect(service.timers, hasLength(1));
      expect(service.remainingSeconds(t), 90);
      expect(notifier.scheduled.single, '${t.id}|Minuteur terminé|Four');
      expect(notifier.times.single, DateTime.utc(2026, 12, 21, 12, 1, 30));

      now = now.add(const Duration(seconds: 30));
      expect(service.remainingSeconds(t), 60);
      now = now.add(const Duration(milliseconds: 500));
      expect(service.remainingSeconds(t), 60);
      now = DateTime.utc(2026, 12, 21, 12, 1, 30);
      expect(service.remainingSeconds(t), 0);
      now = now.add(const Duration(minutes: 5));
      expect(service.remainingSeconds(t), 0);

      service.cancel(t.id);
      expect(service.timers, isEmpty);
      expect(notifier.cancelled, [t.id]);
      service.cancel(t.id);
      expect(notifier.cancelled, hasLength(1));
    });

    test('plusieurs minuteurs en même temps et notifications des changements', () {
      final service = TimerService(now: () => DateTime.utc(2026, 1, 1));
      var changes = 0;
      service.addListener(() => changes += 1);
      service.start(label: 'A', seconds: 60);
      service.start(label: 'B', seconds: 120);
      expect(service.timers.map((t) => t.label), ['A', 'B']);
      expect(changes, 2);
    });
  });

  group('formatClock', () {
    test('formats', () {
      expect(formatClock(0), '0:00');
      expect(formatClock(59), '0:59');
      expect(formatClock(300), '5:00');
      expect(formatClock(3600), '1:00:00');
      expect(formatClock(3725), '1:02:05');
    });
  });
}
