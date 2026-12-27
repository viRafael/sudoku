import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/screens/completion_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/screens/modes_screen.dart';
import 'package:sudoku/presentation/screens/training_screen.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/hint_panel.dart';
import 'package:sudoku/presentation/widgets/sudoku_board.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

const _pt = Settings(language: AppLanguage.portugueseBrazil);

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.scrollUntilVisible(
    find.byKey(key),
    200,
    scrollable: find.byType(Scrollable).last,
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> _openTraining(WidgetTester tester) async {
  await _tap(tester, HomeScreen.modesKey);
  await _tap(tester, ModesScreen.modeKey(GameMode.training));
}

Future<void> _start(WidgetTester tester, HintTechnique technique) async {
  await _tap(tester, TrainingScreen.techniqueKey(technique));
  await _tap(tester, TechniqueScreen.startKey);
}

GameController _controller(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(GameScreen)))
        .read(gameControllerProvider.notifier);

void main() {
  testWidgets('explica, abre o tabuleiro e a dica mostra a técnica', (
    tester,
  ) async {
    final h = Harness(saved: newSession(), settings: _pt);
    await h.pump(tester);
    await _openTraining(tester);
    await _tap(tester, TrainingScreen.techniqueKey(HintTechnique.xWing));
    expect(find.text('X-Wing'), findsOneWidget);
    expect(find.text('Exemplo'), findsOneWidget);
    expect(find.byKey(TechniqueScreen.exampleKey), findsOneWidget);
    await _tap(tester, TechniqueScreen.startKey);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('X-Wing'), findsOneWidget);
    await tester.tap(find.byKey(GameToolbar.hintKey));
    await tester.pumpAndSettle();
    expect(find.byKey(HintPanel.textKey), findsOneWidget);
    expect(find.textContaining('X-Wing', findRichText: true), findsNWidgets(2));
    // A partida normal não mudou.
    expect(h.gameRepo.stored, newSession());
    expect(h.gameRepo.saves, 0);
  });

  testWidgets('concluir não conta nas estatísticas e oferece outro', (
    tester,
  ) async {
    final h = Harness(settings: _pt);
    await h.pump(tester);
    await _openTraining(tester);
    await _start(tester, HintTechnique.nakedPair);
    final repo = h.modeRepo.gameOf(GameMode.training);
    final first = repo.stored!;
    final controller = _controller(tester);
    for (var i = 0; i < 81; i++) {
      if (first.board[i].isEmpty) {
        controller
          ..selectCell(i)
          ..inputNumber(first.solution[i]);
      }
    }
    await tester.pumpAndSettle();
    expect(find.byType(CompletionScreen), findsOneWidget);
    expect(h.statsRepo.stored, GameStats());
    expect(repo.stored, isNull);
    await _tap(tester, CompletionScreen.newGameKey);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(repo.stored!.technique, HintTechnique.nakedPair);
    expect(repo.stored!.board, isNot(first.board));
  });

  testWidgets('sair e voltar continua; trocar pede confirmação', (
    tester,
  ) async {
    final h = Harness(settings: _pt);
    await h.pump(tester);
    await _openTraining(tester);
    await _start(tester, HintTechnique.pointing);
    final started = h.modeRepo.gameOf(GameMode.training).stored!;
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    // A lista voltou rolada até a técnica: o cartão está no alto.
    await tester.drag(find.byType(ListView).last, const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(find.byKey(ModeResumeCard.continueKey), findsOneWidget);
    await _start(tester, HintTechnique.xyWing);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    // A lista voltou rolada até a técnica: o cartão está no alto.
    await tester.drag(find.byType(ListView).last, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ModeResumeCard.continueKey));
    await tester.pumpAndSettle();
    expect(find.byType(SudokuBoard), findsOneWidget);
    expect(h.modeRepo.gameOf(GameMode.training).stored!.board, started.board);
  });

  // Overflow falha o teste.
  testWidgets('todas as técnicas explicadas, com fonte 2×', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await Harness(settings: _pt).pump(tester);
    await _openTraining(tester);
    for (final t in HintTechnique.trainable) {
      await _tap(tester, TrainingScreen.techniqueKey(t));
      // Percorre a explicação inteira.
      await tester.scrollUntilVisible(
        find.byKey(TechniqueScreen.startKey),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }
  });
}
