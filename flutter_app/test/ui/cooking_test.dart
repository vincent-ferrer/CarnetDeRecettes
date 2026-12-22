import 'package:carnet_de_recettes/app/app_controller.dart';
import 'package:carnet_de_recettes/app/timer_service.dart';
import 'package:carnet_de_recettes/services/screen_awake.dart';
import 'package:carnet_de_recettes/storage/storage.dart';
import 'package:carnet_de_recettes/ui/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers.dart';

class FakeAwake implements ScreenAwake {
  int enabled = 0;
  int disabled = 0;

  @override
  Future<void> enable() async => enabled += 1;

  @override
  Future<void> disable() async => disabled += 1;
}

void bigScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

final DateTime fixedNow = DateTime.utc(2026, 12, 21, 12);

Future<AppController> controllerWith(WidgetTester tester, {bool noSteps = false}) async {
  final c = await tester.runAsync(() async {
    final controller = AppController(MemoryStorage());
    await controller.load();
    await controller.upsert(makeRecipe(steps: noSteps ? const [] : null));
    return controller;
  });
  return c!;
}

Future<void> openCooking(WidgetTester tester, AppController c, FakeAwake awake, TimerService timers,
    {int pluses = 0}) async {
  await tester.pumpWidget(CarnetApp(controller: c, screenAwake: awake, timers: timers));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Poulet rôti au citron'));
  await tester.pumpAndSettle();
  for (var i = 0; i < pluses; i++) {
    await tester.tap(find.byKey(const ValueKey('servings-plus')));
    await tester.pump();
  }
  await tester.tap(find.byKey(const ValueKey('start-cooking')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('parcourir les étapes, écran allumé pendant le mode cuisine', (tester) async {
    bigScreen(tester);
    final c = await controllerWith(tester);
    final awake = FakeAwake();
    await openCooking(tester, c, awake, TimerService(now: () => fixedNow));

    expect(awake.enabled, 1);
    expect(awake.disabled, 0);
    expect(find.text('Étape 1 sur 2'), findsOneWidget);
    expect(find.text('Préchauffer le four.'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('previous-step'))).onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('next-step')));
    await tester.pumpAndSettle();
    expect(find.text('Étape 2 sur 2'), findsOneWidget);
    expect(find.text('Faire rôtir.'), findsOneWidget);
    expect(find.text('Terminer'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('previous-step')));
    await tester.pumpAndSettle();
    expect(find.text('Étape 1 sur 2'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('next-step')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('next-step'))); // « Terminer »
    await tester.pumpAndSettle();
    expect(find.text('Étape 2 sur 2'), findsNothing);
    expect(awake.disabled, 1);
  });

  testWidgets('lancer et arrêter un minuteur', (tester) async {
    bigScreen(tester);
    final c = await controllerWith(tester);
    final timers = TimerService(now: () => fixedNow);
    await openCooking(tester, c, FakeAwake(), timers);

    await tester.tap(find.byKey(const ValueKey('next-step')));
    await tester.pumpAndSettle();
    expect(find.text('1 h'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('start-timer-1')));
    await tester.pump();

    expect(timers.timers, hasLength(1));
    expect(find.text('Poulet rôti au citron · étape 2'), findsOneWidget);
    expect(find.text('1:00:00'), findsOneWidget);

    await tester.tap(find.byTooltip('Arrêter le minuteur'));
    await tester.pump();
    expect(timers.timers, isEmpty);
    expect(find.text('1:00:00'), findsNothing);
  });

  testWidgets('un minuteur échu affiche « Terminé »', (tester) async {
    bigScreen(tester);
    final c = await controllerWith(tester);
    var now = fixedNow;
    final timers = TimerService(now: () => now);
    await openCooking(tester, c, FakeAwake(), timers);
    await tester.tap(find.byKey(const ValueKey('next-step')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('start-timer-1')));
    await tester.pump();
    now = fixedNow.add(const Duration(hours: 1, seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Terminé'), findsOneWidget);
  });

  testWidgets('ingrédients à cocher avec recalcul des portions', (tester) async {
    bigScreen(tester);
    final c = await controllerWith(tester);
    await openCooking(tester, c, FakeAwake(), TimerService(now: () => fixedNow));

    await tester.tap(find.byKey(const ValueKey('open-ingredients')));
    await tester.pumpAndSettle();
    expect(find.text('Pour 4 personnes'), findsOneWidget);
    expect(find.text('1,6 kg'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNothing);

    await tester.tap(find.byKey(const ValueKey('cook-servings-plus')));
    await tester.pump();
    expect(find.text('Pour 5 personnes'), findsOneWidget);
    expect(find.text('2 kg'), findsOneWidget);
    expect(find.text('5 gousses'), findsOneWidget);

    await tester.tap(find.text('Citrons'));
    await tester.pump();
    expect(find.byIcon(Icons.check_circle), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('close-ingredients')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-ingredients')));
    await tester.pumpAndSettle();
    // Les choix sont conservés en rouvrant la liste.
    expect(find.text('Pour 5 personnes'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });

  testWidgets('les portions choisies sur la fiche sont reprises en mode cuisine', (tester) async {
    bigScreen(tester);
    final c = await controllerWith(tester);
    await openCooking(tester, c, FakeAwake(), TimerService(now: () => fixedNow), pluses: 2);
    await tester.tap(find.byKey(const ValueKey('open-ingredients')));
    await tester.pumpAndSettle();
    expect(find.text('Pour 6 personnes'), findsOneWidget);
  });

  testWidgets('taille du texte réglable et enregistrée', (tester) async {
    bigScreen(tester);
    final c = await controllerWith(tester);
    await openCooking(tester, c, FakeAwake(), TimerService(now: () => fixedNow));
    expect(c.settings.cookingTextSize, 26);
    await tester.tap(find.byKey(const ValueKey('text-size-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Texte plus grand'));
    await tester.pumpAndSettle();
    expect(c.settings.cookingTextSize, 28);
    await tester.tap(find.byKey(const ValueKey('text-size-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Texte plus petit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('text-size-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Texte plus petit'));
    await tester.pumpAndSettle();
    expect(c.settings.cookingTextSize, 24);
  });

  testWidgets('une recette sans étape ne peut pas être cuisinée', (tester) async {
    bigScreen(tester);
    final c = await controllerWith(tester, noSteps: true);
    await tester.pumpWidget(CarnetApp(controller: c));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Poulet rôti au citron'));
    await tester.pumpAndSettle();
    final button = tester.widget<FilledButton>(find.byKey(const ValueKey('start-cooking')));
    expect(button.onPressed, isNull);
  });
}
