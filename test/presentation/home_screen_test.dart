import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

void main() {
  testWidgets('sem partida salva: os quatro níveis, sem Continuar', (
    tester,
  ) async {
    await Harness().pump(tester);
    for (final name in ['Easy', 'Medium', 'Hard', 'Expert']) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('Choose a level to start'), findsOneWidget);
    expect(find.byKey(HomeScreen.continueKey), findsNothing);
  });

  testWidgets('tocar num nível começa a partida', (tester) async {
    final h = Harness();
    await h.pump(tester);
    await tester.tap(find.byKey(HomeScreen.levelKey(Difficulty.hard)));
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);
    expect(h.generator.requested, [Difficulty.hard]);
    expect(h.gameRepo.stored, isNotNull, reason: 'partida nova é salva');
  });

  testWidgets('com partida salva: Continuar retoma a partida', (tester) async {
    await Harness(saved: newSession()).pump(tester);
    expect(find.text('Game in progress'), findsOneWidget);
    expect(find.text('Medium · 00:00'), findsOneWidget);
    await tester.tap(find.byKey(HomeScreen.continueKey));
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.byKey(GameScreen.pauseKey), findsOneWidget);
  });

  testWidgets('escolher nível com partida salva pede confirmação', (
    tester,
  ) async {
    final h = Harness(saved: newSession());
    await h.pump(tester);
    await tester.tap(find.byKey(HomeScreen.levelKey(Difficulty.easy)));
    await tester.pumpAndSettle();
    expect(find.text('Discard the game in progress?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(h.generator.requested, isEmpty);
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.tap(find.byKey(HomeScreen.levelKey(Difficulty.easy)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard and start'));
    await tester.pumpAndSettle();
    expect(h.generator.requested, [Difficulty.easy]);
    expect(find.byType(GameScreen), findsOneWidget);
  });

  testWidgets('falha na geração mostra aviso e fica no início', (tester) async {
    final h = Harness(generator: FakePuzzleGenerator(fail: true));
    await h.pump(tester);
    await tester.tap(find.byKey(HomeScreen.levelKey(Difficulty.expert)));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't create the game."), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byType(GameScreen), findsNothing);
    // O aviso fica acima dos níveis, sem cobri-los.
    final notice = tester.getRect(find.text('Try again'));
    expect(
      notice.bottom,
      lessThan(tester.getRect(find.text('Difficulty')).top),
    );
  });

  testWidgets('depois da falha, "Try again" cria a partida', (tester) async {
    final h = Harness(generator: FakePuzzleGenerator(fail: true));
    await h.pump(tester);
    await tester.tap(find.byKey(HomeScreen.levelKey(Difficulty.expert)));
    await tester.pumpAndSettle();
    h.generator.fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    expect(h.generator.requested, [Difficulty.expert, Difficulty.expert]);
  });

  for (final saved in [null, newSession()]) {
    final tag = saved == null ? 'sem' : 'com';
    testWidgets('$tag partida salva: níveis no fundo, acima da barra', (
      tester,
    ) async {
      await Harness(saved: saved).pump(tester);
      tester.view.viewPadding = const FakeViewPadding(bottom: 24);
      tester.view.padding = const FakeViewPadding(bottom: 24);
      await tester.pumpAndSettle();
      final last = tester.getRect(
        find.byKey(HomeScreen.levelKey(Difficulty.expert)),
      );
      expect(last.bottom, 844 - 24 - 16);
      expect(tester.getRect(find.text('Sudoku')).top, lessThan(60));
      if (saved != null) {
        expect(
          tester.getRect(find.byKey(HomeScreen.continueKey)).bottom,
          lessThan(200),
        );
      }
    });
  }

  testWidgets('tela baixa com fonte 2×: rola até o último nível', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final h = Harness(saved: newSession());
    await h.pump(tester);
    tester.view.physicalSize = const Size(360, 480);
    await tester.pumpAndSettle();
    final expert = find.byKey(HomeScreen.levelKey(Difficulty.expert));
    expect(tester.getRect(expert).bottom, greaterThan(480));
    await tester.ensureVisible(expert);
    await tester.pumpAndSettle();
    expect(tester.getRect(expert).bottom, lessThanOrEqualTo(480));
    expect(tester.takeException(), isNull);
  });

  testWidgets('em português quando configurado', (tester) async {
    await Harness(
      settings: const Settings(language: AppLanguage.portugueseBrazil),
    ).pump(tester);
    expect(find.text('Dificuldade'), findsOneWidget);
    expect(find.text('Especialista'), findsOneWidget);
    expect(find.text('Escolha um nível para começar'), findsOneWidget);
  });
}
