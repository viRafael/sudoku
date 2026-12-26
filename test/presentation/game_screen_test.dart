import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/settings_controller.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/board_painter.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/number_pad.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

/// Abre a tela de jogo com [session] (pela tela inicial, "Continuar").
Future<Harness> openGame(
  WidgetTester tester, {
  GameSession? session,
  Settings settings = Settings.defaults,
}) async {
  final h = Harness(saved: session ?? newSession(), settings: settings);
  await h.pump(tester);
  await tester.tap(find.byKey(HomeScreen.continueKey));
  await tester.pumpAndSettle();
  return h;
}

Future<void> press(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await tester.pump();
}

int? highlighted(WidgetTester tester, Harness h) =>
    h.container(tester).read(gameControllerProvider)!.highlightNumber;

/// O painter do tabuleiro na tela.
BoardPainter boardPainter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<BoardPainter>()
    .single;

// Célula 2 (linha 1, coluna 3) está vazia e vale 4.
const r1c3 = 'Row 1, column 3';

void main() {
  testWidgets('mostra tabuleiro, cronômetro, erros, ações e teclado', (
    tester,
  ) async {
    await openGame(tester);
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('00:00'), findsOneWidget);
    expect(find.bySemanticsLabel('0 mistakes'), findsOneWidget);
    expect(cellLabel('Row 1, column 1: 5, fixed'), findsOne);
    expect(cellLabel('$r1c3: empty'), findsOne);
    for (var n = 1; n <= 9; n++) {
      expect(find.byKey(NumberPad.keyFor(n)), findsOneWidget);
    }
    for (final k in [
      GameToolbar.undoKey,
      GameToolbar.redoKey,
      GameToolbar.pencilKey,
      GameToolbar.hintKey,
    ]) {
      expect(find.byKey(k), findsOneWidget);
    }
  });

  testWidgets('número correto entra sem erro', (tester) async {
    await openGame(tester);
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(4));
    expect(cellLabel('$r1c3: 4'), findsOne);
    expect(find.bySemanticsLabel('0 mistakes'), findsOneWidget);
  });

  testWidgets('número errado conta erro, vibra e pode ser apagado', (
    tester,
  ) async {
    final h = await openGame(tester);
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(1));
    expect(cellLabel('$r1c3: 1, wrong'), findsOne);
    expect(find.bySemanticsLabel('1 mistake'), findsOneWidget);
    expect(h.feedback.mistakes, 1);

    await press(tester, NumberPad.eraseKey);
    expect(cellLabel('$r1c3: empty'), findsOne);
    expect(
      find.bySemanticsLabel('1 mistake'),
      findsOneWidget,
      reason: 'erros já contados continuam',
    );
  });

  testWidgets('com destaque de erros desligado, o erro não aparece', (
    tester,
  ) async {
    final h = await openGame(
      tester,
      settings: const Settings(highlightErrors: false),
    );
    expect(find.byKey(GameScreen.mistakesKey), findsNothing);
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(1));
    expect(cellLabel('$r1c3: 1'), findsOne);
    expect(find.byKey(GameScreen.mistakesKey), findsNothing);
    expect(h.feedback.mistakes, 0, reason: 'nem vibração de erro');
    expect(h.feedback.taps, greaterThan(0));
    expect(
      h.container(tester).read(gameControllerProvider)!.session.mistakes,
      1,
    );
  });

  testWidgets('toque numa pista é recusado e explicado', (tester) async {
    final h = await openGame(tester);
    await tapCell(tester, 0);
    final taps = h.feedback.taps;
    await press(tester, NumberPad.keyFor(9));
    expect(h.feedback.taps, taps, reason: 'sem vibração de "aceito"');
    expect(h.feedback.rejections, 1);
    expect(find.text('This number is part of the puzzle'), findsOneWidget);
  });

  testWidgets('primeira partida mostra a instrução; lápis ligado avisa', (
    tester,
  ) async {
    await openGame(tester);
    expect(find.text('Tap a cell, then a number'), findsOneWidget);
    await press(tester, GameToolbar.pencilKey);
    expect(find.text('Pencil on'), findsOneWidget);
    expect(find.bySemanticsLabel('Note 4, 7 left'), findsOneWidget);
  });

  testWidgets('desfazer seleciona a célula que mudou', (tester) async {
    final h = await openGame(tester);
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(4));
    await tapCell(tester, 80);
    await press(tester, GameToolbar.undoKey);
    final st = h.container(tester).read(gameControllerProvider)!;
    expect(st.selected, 2);
    expect(st.event?.kind, GameEventKind.undone);
  });

  testWidgets('desfazer com rascunho limpo no vizinho seleciona a jogada', (
    tester,
  ) async {
    final h = await openGame(tester);
    // Rascunho 4 na célula 11 (vizinha da 2 no bloco), depois o 4 na 2.
    await tapCell(tester, 11);
    await press(tester, GameToolbar.pencilKey);
    await press(tester, NumberPad.keyFor(4));
    await press(tester, GameToolbar.pencilKey);
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(4));
    expect(
      h
          .container(tester)
          .read(gameControllerProvider)!
          .session
          .board[11]
          .hasNotes,
      isFalse,
    );
    await tapCell(tester, 80);
    await press(tester, GameToolbar.undoKey);
    final st = h.container(tester).read(gameControllerProvider)!;
    expect(st.selected, 2);
    expect(st.session.board[11].hasNotes, isTrue);
  });

  testWidgets('aviso de toque recusado some ao selecionar outra casa', (
    tester,
  ) async {
    await openGame(tester);
    await tapCell(tester, 0);
    await press(tester, NumberPad.keyFor(9));
    expect(find.text('This number is part of the puzzle'), findsOneWidget);
    await tapCell(tester, 2);
    expect(find.text('This number is part of the puzzle'), findsNothing);
  });

  testWidgets('casa vazia não destaca nenhum número', (tester) async {
    final h = await openGame(tester);
    await tapCell(tester, 0);
    expect(highlighted(tester, h), 5);
    await tapCell(tester, 2);
    expect(h.container(tester).read(gameControllerProvider)!.selected, 2);
    expect(highlighted(tester, h), isNull);
  });

  testWidgets('sem seleção, a tecla destaca o número até tocar numa casa', (
    tester,
  ) async {
    final h = await openGame(tester);
    await press(tester, NumberPad.keyFor(9));
    expect(highlighted(tester, h), 9);
    await tapCell(tester, 2);
    expect(highlighted(tester, h), isNull);
  });

  testWidgets('tecla recusada na pista mantém o destaque da pista', (
    tester,
  ) async {
    final h = await openGame(tester);
    await tapCell(tester, 0);
    await press(tester, NumberPad.keyFor(9));
    expect(highlighted(tester, h), 5);
  });

  testWidgets('anotar numa casa vazia não destaca o número', (tester) async {
    final h = await openGame(tester);
    await tapCell(tester, 2);
    await press(tester, GameToolbar.pencilKey);
    await press(tester, NumberPad.keyFor(7));
    expect(cellLabel('$r1c3: notes 7'), findsOne);
    expect(highlighted(tester, h), isNull);
  });

  testWidgets('destaque acompanha jogar, desfazer, refazer, apagar e dica', (
    tester,
  ) async {
    final h = await openGame(tester);
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(4));
    expect(highlighted(tester, h), 4);
    await press(tester, GameToolbar.undoKey);
    expect(highlighted(tester, h), isNull);
    await press(tester, GameToolbar.redoKey);
    expect(highlighted(tester, h), 4);
    await press(tester, NumberPad.eraseKey);
    expect(highlighted(tester, h), isNull);
    await press(tester, GameToolbar.hintKey);
    expect(highlighted(tester, h), 4);
  });

  for (final same in [true, false]) {
    for (final units in [true, false]) {
      testWidgets('fundos com números iguais=$same e vizinhas=$units', (
        tester,
      ) async {
        await openGame(
          tester,
          settings: Settings(highlightSameNumbers: same, highlightUnits: units),
        );
        const t = SudokuTokens.light;
        // Outra ocorrência do 5 da célula 0, fora da linha, coluna e bloco.
        final other = newSession().board.cells.indexWhere(
          (c) => c.value == 5,
          1,
        );
        await tapCell(tester, 0);
        final p = boardPainter(tester);
        expect(p.backgroundFor(0), t.selectedCell);
        expect(p.backgroundFor(other), same ? t.sameNumber : null);
        expect(p.backgroundFor(8), units ? t.highlight : null);

        // Casa vazia: só as vizinhas, se a opção estiver ligada.
        await tapCell(tester, 2);
        final empty = boardPainter(tester);
        expect(empty.backgroundFor(2), t.selectedCell);
        expect(empty.backgroundFor(other), isNot(t.sameNumber));
        expect(empty.backgroundFor(8), units ? t.highlight : null);
      });
    }
  }

  testWidgets('números repetidos são marcados sem denunciar o erro', (
    tester,
  ) async {
    await openGame(
      tester,
      settings: const Settings(
        highlightErrors: false,
        highlightConflicts: true,
      ),
    );
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(5));
    expect(cellLabel('$r1c3: 5, repeated'), findsOne);
    expect(cellLabel('Row 1, column 1: 5, fixed, repeated'), findsOne);
    expect(boardPainter(tester).conflicts, {0, 2});
    expect(boardPainter(tester).backgroundFor(0), SudokuTokens.light.conflict);
    // Errado, mas sem repetir nada: nenhuma marca.
    await press(tester, NumberPad.keyFor(1));
    expect(cellLabel('$r1c3: 1'), findsOne);
    expect(boardPainter(tester).conflicts, isEmpty);
  });

  testWidgets('números repetidos não são marcados por padrão', (tester) async {
    await openGame(tester);
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(5));
    expect(boardPainter(tester).conflicts, isEmpty);
  });

  testWidgets('pista não muda', (tester) async {
    await openGame(tester);
    await tapCell(tester, 0);
    await press(tester, NumberPad.keyFor(9));
    await press(tester, NumberPad.eraseKey);
    expect(cellLabel('Row 1, column 1: 5, fixed'), findsOne);
  });

  testWidgets('lápis anota candidatos; número definitivo os substitui', (
    tester,
  ) async {
    await openGame(tester);
    await tapCell(tester, 2);
    await press(tester, GameToolbar.pencilKey);
    await press(tester, NumberPad.keyFor(2));
    await press(tester, NumberPad.keyFor(7));
    expect(cellLabel('$r1c3: notes 2 7'), findsOne);
    await press(tester, NumberPad.keyFor(2));
    expect(cellLabel('$r1c3: notes 7'), findsOne);

    await press(tester, GameToolbar.pencilKey);
    await press(tester, NumberPad.keyFor(4));
    expect(cellLabel('$r1c3: 4'), findsOne);
  });

  testWidgets('com o lápis, preenche todas as anotações num passo', (
    tester,
  ) async {
    final h = await openGame(tester);
    expect(find.byKey(GameScreen.fillNotesKey), findsNothing);
    await tapCell(tester, 2);
    await press(tester, GameToolbar.pencilKey);
    await press(tester, GameScreen.fillNotesKey);
    expect(cellLabel('$r1c3: notes 1 2 4'), findsOne);
    final st = h.container(tester).read(gameControllerProvider)!;
    expect(st.session.undoStack, hasLength(1));
    await press(tester, GameToolbar.undoKey);
    expect(cellLabel('$r1c3: empty'), findsOne);
    final undone = h.container(tester).read(gameControllerProvider)!;
    expect(undone.selected, 2, reason: 'a seleção não pula');
    expect(undone.session.canUndo, isFalse);
  });

  testWidgets('dica em dois passos: técnica primeiro, valor depois', (
    tester,
  ) async {
    final h = await openGame(
      tester,
      settings: const Settings(twoStepHints: true),
    );
    GameState read() => h.container(tester).read(gameControllerProvider)!;
    await press(tester, GameToolbar.hintKey);
    final clue = read().clue!;
    expect(read().session.canUndo, isFalse, reason: 'nada revelado');
    expect(read().session.hintsUsed, 0);
    expect(boardPainter(tester).focusUnit, clue.unit);
    expect(find.textContaining('Tap Hint again'), findsOneWidget);

    await press(tester, GameToolbar.hintKey);
    final s = read().session;
    expect(s.board[clue.cell].value, s.solution[clue.cell]);
    expect(s.hintsUsed, 1);
    expect(read().clue, isNull);
    expect(boardPainter(tester).focusUnit, isNull);
  });

  testWidgets('dica em dois passos: uma jogada descarta a explicação', (
    tester,
  ) async {
    final h = await openGame(
      tester,
      settings: const Settings(twoStepHints: true),
    );
    await press(tester, GameToolbar.hintKey);
    await tapCell(tester, 2);
    expect(h.container(tester).read(gameControllerProvider)!.clue, isNotNull);
    await press(tester, NumberPad.keyFor(4));
    expect(h.container(tester).read(gameControllerProvider)!.clue, isNull);
  });

  testWidgets('número e seleção crescem de 90% a 100% em 120 ms', (
    tester,
  ) async {
    await openGame(tester);
    await tapCell(tester, 2);
    expect(boardPainter(tester).selectScale, closeTo(0.9, 0.001));
    await tester.pump(const Duration(milliseconds: 120));
    expect(boardPainter(tester).selectScale, 1);

    await press(tester, NumberPad.keyFor(4));
    expect(boardPainter(tester).enterCell, 2);
    expect(boardPainter(tester).enterScale, closeTo(0.9, 0.001));
    await tester.pump(const Duration(milliseconds: 60));
    expect(boardPainter(tester).enterScale, inExclusiveRange(0.9, 1));
    await tester.pump(const Duration(milliseconds: 60));
    expect(boardPainter(tester).enterScale, 1);
  });

  testWidgets('sem animação quando o sistema pede menos movimento', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await openGame(tester);
    await tapCell(tester, 2);
    expect(boardPainter(tester).selectScale, 1);
    await press(tester, NumberPad.keyFor(4));
    expect(boardPainter(tester).enterScale, 1);
  });

  group('número primeiro', () {
    const mode = Settings(numberFirst: true);
    GameState read(WidgetTester tester, Harness h) =>
        h.container(tester).read(gameControllerProvider)!;

    testWidgets('a tecla prende o número e cada casa vazia o recebe', (
      tester,
    ) async {
      final h = await openGame(tester, settings: mode);
      expect(find.text('Pick a number, then tap the cells'), findsOneWidget);
      await press(tester, NumberPad.keyFor(4));
      expect(find.text('Number 4: tap the empty cells'), findsOneWidget);
      expect(highlighted(tester, h), 4);
      await tapCell(tester, 2);
      await tapCell(tester, 3);
      expect(read(tester, h).session.board[2].value, 4);
      expect(read(tester, h).session.board[3].value, 4);
      // Casa com número: só seleciona.
      await tapCell(tester, 0);
      expect(cellLabel('Row 1, column 1: 5, fixed'), findsOne);
      expect(h.feedback.rejections, 0);
      expect(read(tester, h).selected, 0);
    });

    testWidgets('tocar de novo solta; as casas voltam a só selecionar', (
      tester,
    ) async {
      final h = await openGame(tester, settings: mode);
      await press(tester, NumberPad.keyFor(4));
      await press(tester, NumberPad.keyFor(4));
      await tapCell(tester, 2);
      expect(read(tester, h).session.board[2].isEmpty, isTrue);
      expect(highlighted(tester, h), isNull);
    });

    testWidgets('trocar de número não mexe na casa selecionada', (
      tester,
    ) async {
      final h = await openGame(tester, settings: mode);
      await tapCell(tester, 2);
      await press(tester, NumberPad.keyFor(4));
      expect(read(tester, h).session.canUndo, isFalse);
    });

    testWidgets('funciona com o lápis e a borracha', (tester) async {
      final h = await openGame(tester, settings: mode);
      await press(tester, GameToolbar.pencilKey);
      await press(tester, NumberPad.keyFor(7));
      await tapCell(tester, 2);
      expect(cellLabel('$r1c3: notes 7'), findsOne);
      await press(tester, GameToolbar.pencilKey);
      await tapCell(tester, 2);
      expect(cellLabel('$r1c3: 7, wrong'), findsOne);
      await press(tester, NumberPad.eraseKey);
      expect(read(tester, h).session.board[2].isEmpty, isTrue);
    });

    testWidgets('o número solta quando os nove estão colocados', (
      tester,
    ) async {
      final givens = List<int>.of(puzzleSolution)
        ..[2] = 0
        ..[3] = 0;
      final h = await openGame(
        tester,
        settings: mode,
        session: GameSession.start(
          difficulty: Difficulty.easy,
          givens: givens,
          solution: puzzleSolution,
        ),
      );
      await press(tester, NumberPad.keyFor(4));
      await tapCell(tester, 2);
      expect(read(tester, h).pinnedNumber, isNull);
    });

    testWidgets('desligar o modo solta o número', (tester) async {
      final h = await openGame(tester, settings: mode);
      await press(tester, NumberPad.keyFor(4));
      await h
          .container(tester)
          .read(settingsControllerProvider.notifier)
          .update((s) => s.copyWith(numberFirst: false));
      await tester.pump();
      expect(read(tester, h).pinnedNumber, isNull);
    });
  });

  testWidgets('desfazer e refazer', (tester) async {
    await openGame(tester);
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(4));
    await press(tester, GameToolbar.undoKey);
    expect(cellLabel('$r1c3: empty'), findsOne);
    await press(tester, GameToolbar.redoKey);
    expect(cellLabel('$r1c3: 4'), findsOne);
  });

  testWidgets('dica revela a célula selecionada', (tester) async {
    await openGame(tester);
    await tapCell(tester, 2);
    await press(tester, GameToolbar.hintKey);
    expect(cellLabel('$r1c3: 4'), findsOne);
    expect(find.bySemanticsLabel('0 mistakes'), findsOneWidget);
  });

  testWidgets('tecla some com os nove corretos e volta ao apagar', (
    tester,
  ) async {
    // Faltam só as células 2 (4) e 3 (6).
    final givens = List<int>.of(puzzleSolution)
      ..[2] = 0
      ..[3] = 0;
    await openGame(
      tester,
      session: GameSession.start(
        difficulty: Difficulty.easy,
        givens: givens,
        solution: puzzleSolution,
      ),
    );
    expect(find.byKey(NumberPad.keyFor(5)), findsNothing);
    expect(find.byKey(NumberPad.keyFor(4)), findsOneWidget);
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(4));
    expect(find.byKey(NumberPad.keyFor(4)), findsNothing);
    await press(tester, NumberPad.eraseKey);
    expect(find.byKey(NumberPad.keyFor(4)), findsOneWidget);
  });

  testWidgets('cada tecla mostra e anuncia quantos faltam', (tester) async {
    await openGame(tester);
    String left(int n) =>
        tester.widget<Text>(find.byKey(NumberPad.remainingKey(n))).data!;
    expect(left(4), '7');
    expect(find.bySemanticsLabel('Number 4, 7 left'), findsOneWidget);
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(4));
    expect(left(4), '6');
    expect(find.bySemanticsLabel('Number 4, 6 left'), findsOneWidget);
    // Errado: com o destaque de erros ligado, não conta.
    await press(tester, NumberPad.keyFor(1));
    expect(left(1), '6');
  });

  testWidgets('com o destaque de erros desligado, o contador inclui errados', (
    tester,
  ) async {
    await openGame(tester, settings: const Settings(highlightErrors: false));
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(1));
    expect(find.bySemanticsLabel('Number 1, 5 left'), findsOneWidget);
  });

  testWidgets('com a opção desligada, as teclas ficam', (tester) async {
    await openGame(
      tester,
      settings: const Settings(hideCompletedNumbers: false),
    );
    expect(find.byKey(NumberPad.keyFor(5)), findsOneWidget);
  });

  testWidgets('pausar esmaece o tabuleiro e retomar volta ao jogo', (
    tester,
  ) async {
    final h = await openGame(tester);
    await press(tester, GameScreen.pauseKey);
    await tester.pumpAndSettle();
    expect(find.text('Game paused'), findsOneWidget);
    expect(find.text('00:00 · paused'), findsOneWidget);
    expect(find.byKey(NumberPad.keyFor(1)), findsNothing);
    expect(h.gameRepo.stored!.isPaused, isTrue, reason: 'salva ao pausar');

    await tester.tap(find.byKey(GameScreen.resumeKey));
    await tester.pumpAndSettle();
    expect(find.text('Game paused'), findsNothing);
    expect(find.byKey(NumberPad.keyFor(1)), findsOneWidget);
  });

  testWidgets('voltar ao início pausa e mantém a partida', (tester) async {
    await openGame(tester);
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(4));
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.byKey(HomeScreen.continueKey), findsOneWidget);
  });

  testWidgets('cronômetro oculto nas configurações', (tester) async {
    await openGame(tester, settings: const Settings(showTimer: false));
    expect(find.byKey(GameScreen.timerKey), findsNothing);
    expect(find.byKey(GameScreen.pauseKey), findsOneWidget);
  });

  testWidgets('salva depois das jogadas, agrupando ações seguidas', (
    tester,
  ) async {
    final h = await openGame(tester);
    final before = h.gameRepo.saves;
    await tapCell(tester, 2);
    await press(tester, NumberPad.keyFor(1));
    await press(tester, NumberPad.keyFor(4));
    expect(h.gameRepo.saves, before);
    await tester.pump(const Duration(milliseconds: 500));
    expect(h.gameRepo.saves, before + 1);
    expect(h.gameRepo.stored!.board[2].value, 4);
  });

  testWidgets('ir para segundo plano pausa e salva', (tester) async {
    final h = await openGame(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    expect(h.gameRepo.stored!.isPaused, isTrue);
    // Com o app oculto não há quadros; ao voltar, a partida está pausada.
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Game paused'), findsOneWidget);
  });

  testWidgets('configurações abertas e app em segundo plano: volta pausado', (
    tester,
  ) async {
    await openGame(tester);
    await tester.tap(find.byKey(GameScreen.settingsKey));
    await tester.pumpAndSettle();
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Game paused'), findsOneWidget);
  });

  testWidgets('configurações abertas pelo jogo: ao voltar, retoma', (
    tester,
  ) async {
    await openGame(tester);
    await tester.tap(find.byKey(GameScreen.settingsKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Game paused'), findsNothing);
    expect(find.byKey(NumberPad.keyFor(1)), findsOneWidget);
  });
}
