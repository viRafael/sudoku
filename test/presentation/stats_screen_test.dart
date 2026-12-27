import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/screens/stats_screen.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

GameStats _stats(List<(Difficulty, Duration, int hints)> games) {
  var s = GameStats();
  for (final (i, (level, elapsed, hints)) in games.indexed) {
    s = s.record(
      GameSession.start(
        difficulty: level,
        givens: List.of(puzzleSolution)..[i] = 0,
        solution: puzzleSolution,
      ).copyWith(elapsed: elapsed, hintsUsed: hints),
    );
  }
  return s;
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byKey(HomeScreen.statsKey));
  await tester.pumpAndSettle();
  expect(find.byType(StatsScreen), findsOneWidget);
}

Finder _in(Difficulty d, String text) => find.descendant(
  of: find.byKey(StatsScreen.levelKey(d)),
  matching: find.text(text),
);

void main() {
  testWidgets('nenhuma partida: uma mensagem só, e voltar', (tester) async {
    final h = Harness();
    await h.pump(tester);
    expect(h.statsRepo.loads, 0, reason: 'o início não lê as estatísticas');
    await _open(tester);
    expect(find.textContaining('No games yet'), findsOneWidget);
    expect(find.text('Easy'), findsNothing);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('concluídas, melhor tempo e média por nível', (tester) async {
    final h = Harness();
    h.statsRepo.stored = _stats([
      (Difficulty.easy, const Duration(minutes: 3, seconds: 10), 0),
      (Difficulty.easy, const Duration(minutes: 5), 0),
      (Difficulty.easy, const Duration(seconds: 5), 1),
      (Difficulty.hard, const Duration(minutes: 1), 3),
    ]);
    await h.pump(tester);
    await _open(tester);
    expect(_in(Difficulty.easy, '3'), findsOneWidget);
    expect(_in(Difficulty.easy, '03:10'), findsOneWidget);
    expect(_in(Difficulty.easy, '04:05'), findsOneWidget);
    expect(_in(Difficulty.medium, 'No games yet'), findsOneWidget);
    expect(_in(Difficulty.hard, '1'), findsOneWidget);
    expect(
      _in(Difficulty.hard, 'No times: every game used a hint'),
      findsOneWidget,
    );
    expect(find.text('01:00'), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'^Best time\s03:10$')), findsOne);
  });

  testWidgets('números novos aparecem ao abrir de novo', (tester) async {
    final h = Harness();
    await h.pump(tester);
    await _open(tester);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    h.statsRepo.stored = _stats([
      (Difficulty.expert, const Duration(hours: 1, minutes: 2), 0),
    ]);
    await _open(tester);
    expect(_in(Difficulty.expert, '1:02:00'), findsNWidgets(2));
  });

  testWidgets('avisa uma vez que a contagem recomeçou', (tester) async {
    final h = Harness();
    h.statsRepo.stored = GameStats(restarted: true);
    await h.pump(tester);
    await _open(tester);
    expect(find.textContaining('the count started over'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await _open(tester);
    expect(find.textContaining('the count started over'), findsNothing);
  });

  testWidgets('falha de leitura mostra um aviso', (tester) async {
    final h = Harness();
    h.statsRepo.fail = true;
    await h.pump(tester);
    await _open(tester);
    expect(find.textContaining("Couldn't read"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Overflow falha o teste.
  for (final language in [AppLanguage.english, AppLanguage.portugueseBrazil]) {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      testWidgets('fonte 2× em 360×720: ${language.name}, ${theme.name}', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final h = Harness(
          saved: newSession(),
          settings: Settings(language: language, theme: theme),
        );
        h.statsRepo.stored = _stats([
          (Difficulty.easy, const Duration(hours: 12, minutes: 34), 0),
          (Difficulty.hard, const Duration(minutes: 1), 3),
        ]);
        await h.pump(tester);
        tester.view.physicalSize = const Size(360, 720);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await _open(tester);
        await tester.scrollUntilVisible(
          find.byKey(StatsScreen.levelKey(Difficulty.expert)),
          200,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
