import 'package:carnet_de_recettes/app/timer_service.dart';
import 'package:carnet_de_recettes/services/local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

class FailingNotifier implements TimerNotifier {
  @override
  Future<void> schedule({required String id, required DateTime at, required String title, required String body}) async {
    throw Exception('notifications indisponibles');
  }

  @override
  Future<void> cancel(String id) async {
    throw Exception('notifications indisponibles');
  }
}

void main() {
  test('identifiant de notification : stable, positif, tient sur 32 bits', () {
    const id = 'a3f9c2e1-0000-4000-8000-000000000001';
    expect(notificationIdFor(id), notificationIdFor(id));
    expect(notificationIdFor(id), isNot(notificationIdFor('autre-identifiant')));
    for (final s in ['', 'x', id, 'é' * 200]) {
      final n = notificationIdFor(s);
      expect(n, greaterThanOrEqualTo(0));
      expect(n, lessThanOrEqualTo(0x7fffffff));
    }
  });

  test('un échec de notification ne casse pas le minuteur', () async {
    final service = TimerService(notifier: FailingNotifier());
    final t = service.start(label: 'Four', seconds: 60);
    await Future<void>.delayed(Duration.zero);
    expect(service.timers, hasLength(1));
    service.cancel(t.id);
    await Future<void>.delayed(Duration.zero);
    expect(service.timers, isEmpty);
  });
}
