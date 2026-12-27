import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/presentation/screens/completion_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/hint_panel.dart';
import 'package:sudoku/presentation/widgets/number_pad.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

void main() {
  testWidgets('completar o tabuleiro leva à tela de conclusão', (tester) async {
    final h = Harness(saved: almostSolved());
    await h.pump(tester);
    await tester.tap(find.byKey(HomeScreen.continueKey));
    await tester.pumpAndSettle();

    h.clock.advance(const Duration(minutes: 4, seconds: 12));
    await tapCell(tester, 2);
    await tester.tap(find.byKey(NumberPad.keyFor(4)));
    h.clock.advance(const Duration(minutes: 1));
    await tester.pumpAndSettle();

    expect(find.byType(CompletionScreen), findsOneWidget);
    expect(find.text('04:12'), findsOneWidget);
    expect(find.text('Puzzle solved'), findsOneWidget);
    expect(find.text('Easy · 0 mistakes · no hints'), findsOneWidget);
    expect(find.byKey(CompletionScreen.solvedBoardKey), findsOneWidget);
    expect(find.bySemanticsLabel('Solved board'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('^Row ')),
      findsNothing,
      reason: 'o leitor de tela não lê as 81 células',
    );
    expect(h.gameRepo.stored, isNull, reason: 'salvamento apagado');
    expect(h.feedback.completions, 1);
    final level = h.statsRepo.stored[Difficulty.easy];
    expect(level.completed, 1);
    expect(level.best, const Duration(minutes: 4, seconds: 12));

    await tester.tap(find.byKey(CompletionScreen.newGameKey));
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);
  });

  testWidgets('voltar ao início depois de concluir, sem Continuar', (
    tester,
  ) async {
    await Harness(saved: almostSolved()).pump(tester);
    await tester.tap(find.byKey(HomeScreen.continueKey));
    await tester.pumpAndSettle();
    await tapCell(tester, 2);
    await tester.tap(find.byKey(NumberPad.keyFor(4)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Back to start'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byKey(HomeScreen.continueKey), findsNothing);
  });

  testWidgets('dicas sem limite também concluem a partida', (tester) async {
    final h = Harness(saved: newSession());
    await h.pump(tester);
    await tester.tap(find.byKey(HomeScreen.continueKey));
    await tester.pumpAndSettle();
    final empties = puzzleGivens.where((v) => v == 0).length;
    for (var i = 0; i < empties; i++) {
      await tester.tap(find.byKey(GameToolbar.hintKey));
      await tester.pump();
      await tester.tap(find.byKey(HintPanel.showKey));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byType(CompletionScreen), findsOneWidget);
    final level = h.statsRepo.stored[Difficulty.medium];
    expect(level.completed, 1);
    expect(level.best, isNull, reason: 'com dica, fica fora dos tempos');
  });

  testWidgets('descartar a partida não conta nas estatísticas', (tester) async {
    final h = Harness(saved: newSession());
    await h.pump(tester);
    await tester.tap(find.byKey(HomeScreen.levelKey(Difficulty.easy)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard and start'));
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    expect(h.statsRepo.stored, GameStats());
  });

  testWidgets('partida nova não é apagada pela remoção da anterior', (
    tester,
  ) async {
    final h = Harness(saved: almostSolved());
    final slow = Completer<void>();
    h.statsRepo.gate = slow.future;
    await h.pump(tester);
    await tester.tap(find.byKey(HomeScreen.continueKey));
    await tester.pumpAndSettle();
    await tapCell(tester, 2);
    await tester.tap(find.byKey(NumberPad.keyFor(4)));
    await tester.pumpAndSettle();
    // Disco lento: "Nova partida" espera a anterior terminar de fechar.
    await tester.tap(find.byKey(CompletionScreen.newGameKey));
    await tester.pump();
    expect(h.generator.requested, isEmpty);
    slow.complete();
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    expect(h.gameRepo.stored, isNotNull);
    expect(h.gameRepo.stored!.isCompleted, isFalse);
  });
}
