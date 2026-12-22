import 'package:flutter/foundation.dart';

import '../domain/uuid.dart';

/// Programme (ou annule) une notification à l'échéance d'un minuteur.
/// Implémentation réelle ajoutée au lot suivant ; ici, aucune notification.
abstract class TimerNotifier {
  Future<void> schedule({required String id, required DateTime at, required String title, required String body});
  Future<void> cancel(String id);
}

class NoopTimerNotifier implements TimerNotifier {
  const NoopTimerNotifier();

  @override
  Future<void> schedule({required String id, required DateTime at, required String title, required String body}) async {}

  @override
  Future<void> cancel(String id) async {}
}

class RunningTimer {
  const RunningTimer({required this.id, required this.label, required this.end});

  final String id;
  final String label;
  final DateTime end;
}

/// Minuteurs en cours (plusieurs en même temps). L'heure est injectable pour les tests.
class TimerService extends ChangeNotifier {
  TimerService({DateTime Function()? now, TimerNotifier? notifier})
      : _now = now ?? DateTime.now,
        notifier = notifier ?? const NoopTimerNotifier();

  final DateTime Function() _now;
  final TimerNotifier notifier;
  final List<RunningTimer> _timers = [];

  List<RunningTimer> get timers => List.unmodifiable(_timers);

  /// Secondes restantes, arrondies vers le haut, jamais négatives.
  int remainingSeconds(RunningTimer t) {
    final ms = t.end.difference(_now()).inMilliseconds;
    return ms <= 0 ? 0 : (ms / 1000).ceil();
  }

  RunningTimer start({required String label, required int seconds}) {
    final timer = RunningTimer(
      id: newUuid(),
      label: label,
      end: _now().add(Duration(seconds: seconds)),
    );
    _timers.add(timer);
    notifier
        .schedule(id: timer.id, at: timer.end, title: 'Minuteur terminé', body: label)
        .catchError((Object _) {});
    notifyListeners();
    return timer;
  }

  void cancel(String id) {
    final before = _timers.length;
    _timers.removeWhere((t) => t.id == id);
    if (_timers.length == before) return;
    notifier.cancel(id).catchError((Object _) {});
    notifyListeners();
  }
}

/// Affichage d'une durée en secondes : « 5:00 » ou « 1:00:00 ».
String formatClock(int total) {
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  if (h > 0) return '$h:${two(m)}:${two(s)}';
  return '$m:${two(s)}';
}
