import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/usecases/place_number.dart';
import 'package:sudoku/domain/usecases/toggle_note.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/widgets/board_painter.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/hint_panel.dart';
import 'package:sudoku/presentation/widgets/number_pad.dart';
import 'package:sudoku/presentation/widgets/sudoku_board.dart';

import '../support/app_harness.dart';
import '../support/hint_boards.dart';

Future<Harness> open(
  WidgetTester tester,
  GameSession session, {
  Settings settings = const Settings(language: AppLanguage.portugueseBrazil),
  Size? size,
}) async {
  final h = Harness(saved: session, settings: settings);
  await h.pump(tester);
  if (size != null) tester.view.physicalSize = size;
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(HomeScreen.continueKey));
  await tester.pumpAndSettle();
  return h;
}

Future<void> press(WidgetTester tester, Key key) async {
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

GameState read(WidgetTester tester, Harness h) =>
    h.container(tester).read(gameControllerProvider)!;

BoardPainter painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<BoardPainter>()
    .single;

String panelText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(HintPanel.textKey)).textSpan!.toPlainText();

/// Um número errado na célula 23 (vale 6), que está vazia.
GameSession withMistake() => const PlaceNumber()(pointingGame(), 23, 8);

void main() {
  testWidgets('três camadas: onde olhar, por que funciona e o número', (
    tester,
  ) async {
    final h = await open(tester, pointingGame());
    await press(tester, GameToolbar.hintKey);
    expect(panelText(tester), startsWith('Candidatos alinhados (Pointing)'));
    expect(
      panelText(tester),
      contains('Olhe o bloco 1 (em cima, à esquerda).'),
    );
    expect(painter(tester).hint!.units, [18]);
    expect(painter(tester).hint!.pattern, isEmpty);
    expect(painter(tester).hint!.crossedOut, isEmpty);
    expect(read(tester, h).session.hintsUsed, 0);

    await press(tester, HintPanel.nextKey);
    expect(panelText(tester), contains('Passo 1 de 2'));
    expect(panelText(tester), contains('todas na linha 3'));
    final marks = painter(tester).hint!;
    expect(marks.pattern, [18, 20]);
    expect(marks.crossedOut, {(cell: 23, value: 2)});
    expect(marks.candidates[23], [2, 6]);
    expect(find.text('Próximo passo'), findsOneWidget);
    expect(read(tester, h).session.hintsUsed, 1);

    await press(tester, HintPanel.nextKey);
    expect(panelText(tester), contains('Passo 2 de 2'));
    expect(panelText(tester), contains('só pode ser 6'));
    expect(painter(tester).hint!.candidates, {
      23: [6],
    });
    expect(find.byKey(HintPanel.nextKey), findsNothing);
    expect(read(tester, h).session.canUndo, isFalse, reason: 'nada mudou');

    await press(tester, HintPanel.showKey);
    final s = read(tester, h).session;
    expect(s.board[23].value, 6);
    expect(s.hintsUsed, 1);
    expect(find.byType(HintPanel), findsNothing);
    expect(find.text('Dica: 6 na linha 3, coluna 6'), findsOneWidget);
  });

  testWidgets('"Ver o número" vale desde a primeira camada', (tester) async {
    final h = await open(tester, pointingGame());
    await press(tester, GameToolbar.hintKey);
    await press(tester, HintPanel.showKey);
    expect(read(tester, h).session.board[23].value, 6);
    expect(read(tester, h).session.hintsUsed, 1);
  });

  testWidgets('conta uma vez, mesmo fechando, reabrindo e desfazendo', (
    tester,
  ) async {
    final h = await open(tester, pointingGame());
    int used() => read(tester, h).session.hintsUsed;
    for (var i = 0; i < 2; i++) {
      await press(tester, GameToolbar.hintKey);
      await press(tester, HintPanel.closeKey);
    }
    expect(used(), 0, reason: 'só a primeira camada não conta');
    for (var i = 0; i < 2; i++) {
      await press(tester, GameToolbar.hintKey);
      await press(tester, HintPanel.nextKey);
      await press(tester, HintPanel.closeKey);
      expect(used(), 1);
    }
    await press(tester, GameToolbar.hintKey);
    await press(tester, HintPanel.showKey);
    await press(tester, GameToolbar.undoKey);
    await press(tester, GameToolbar.hintKey);
    await press(tester, HintPanel.showKey);
    expect(used(), 1);
    // A contagem vai para o arquivo salvo.
    await tester.pump(const Duration(seconds: 1));
    expect(h.gameRepo.stored!.hintsUsed, 1);
    expect(h.gameRepo.stored!.hintedCells, {23});
  });

  testWidgets('o tabuleiro não muda de lugar nem de tamanho', (tester) async {
    await open(tester, xyChainGame());
    final before = tester.getRect(find.byKey(SudokuBoard.boardKey));
    void same() =>
        expect(tester.getRect(find.byKey(SudokuBoard.boardKey)), before);
    await press(tester, GameToolbar.hintKey);
    same();
    final panel = tester.getRect(find.byType(HintPanel));
    expect(panel.top, greaterThan(before.bottom));
    await press(tester, HintPanel.nextKey);
    same();
    await press(tester, HintPanel.nextKey);
    same();
    await press(tester, HintPanel.closeKey);
    same();
  });

  testWidgets('a explicação não mexe nas anotações nem na seleção', (
    tester,
  ) async {
    var s = pointingGame();
    s = const ToggleNote()(s, 23, 9);
    s = const ToggleNote()(s, 18, 4);
    final h = await open(tester, s);
    await tapCell(tester, 1);
    final board = read(tester, h).session.board;
    await press(tester, GameToolbar.hintKey);
    expect(painter(tester).selected, isNull);
    await press(tester, HintPanel.nextKey);
    // Tocar no tabuleiro com a dica aberta não faz nada.
    await tapCell(tester, 3);
    await press(tester, HintPanel.closeKey);
    expect(read(tester, h).session.board, board);
    expect(read(tester, h).selected, 1);
    expect(painter(tester).selected, 1);
    expect(painter(tester).hint, isNull);
  });

  testWidgets('número preso: tocar no tabuleiro com a dica aberta não joga', (
    tester,
  ) async {
    final h = await open(
      tester,
      pointingGame(),
      settings: const Settings(numberFirst: true),
    );
    await press(tester, NumberPad.keyFor(6));
    await press(tester, GameToolbar.hintKey);
    await tapCell(tester, 23);
    expect(read(tester, h).session.board[23].isEmpty, isTrue);
  });

  testWidgets('voltar fecha a dica antes de sair; pausar a mantém', (
    tester,
  ) async {
    final h = await open(tester, pointingGame());
    await press(tester, GameToolbar.hintKey);
    await press(tester, HintPanel.nextKey);
    await press(tester, GameScreen.pauseKey);
    expect(find.byType(HintPanel), findsNothing);
    expect(painter(tester).hint, isNull);
    await press(tester, GameScreen.resumeKey);
    expect(panelText(tester), contains('Passo 1 de 2'));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HintPanel), findsNothing);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(read(tester, h).hint, isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('dica direta nas configurações: coloca o número na hora', (
    tester,
  ) async {
    final h = await open(
      tester,
      pointingGame(),
      settings: const Settings(explainHints: false),
    );
    await tapCell(tester, 1);
    await press(tester, GameToolbar.hintKey);
    expect(find.byType(HintPanel), findsNothing);
    expect(read(tester, h).session.board[1].value, 6);
    expect(read(tester, h).session.hintsUsed, 1);
  });

  group('número errado no tabuleiro', () {
    testWidgets('destaque desligado: só avisa, e pergunta se mostra onde', (
      tester,
    ) async {
      final h = await open(
        tester,
        withMistake(),
        settings: const Settings(
          language: AppLanguage.portugueseBrazil,
          highlightErrors: false,
        ),
      );
      await press(tester, GameToolbar.hintKey);
      expect(panelText(tester), contains('Há um número errado no tabuleiro'));
      expect(panelText(tester), isNot(matches(r'\d')));
      expect(painter(tester).hint!.pattern, isEmpty);
      expect(find.byKey(HintPanel.showKey), findsNothing);

      await tester.tap(find.text('Agora não'));
      await tester.pumpAndSettle();
      expect(read(tester, h).selected, isNull, reason: 'não entrega onde');
      expect(read(tester, h).session.hintsUsed, 0);

      await press(tester, GameToolbar.hintKey);
      await press(tester, HintPanel.nextKey);
      expect(panelText(tester), contains('O 8 na linha 3, coluna 6'));
      expect(painter(tester).hint!.pattern, [23]);
      expect(read(tester, h).session.hintsUsed, 1);

      await press(tester, HintPanel.showKey);
      expect(read(tester, h).session.board[23].value, 6);
      expect(read(tester, h).session.hintsUsed, 1);
    });

    testWidgets('dica direta, destaque desligado: também pergunta antes', (
      tester,
    ) async {
      final h = await open(
        tester,
        withMistake(),
        settings: const Settings(
          language: AppLanguage.portugueseBrazil,
          highlightErrors: false,
          explainHints: false,
        ),
      );
      // Nem com uma célula vazia selecionada, nem com a errada.
      for (final cell in [1, 23]) {
        await tapCell(tester, cell);
        final before = read(tester, h).session;
        await press(tester, GameToolbar.hintKey);
        expect(panelText(tester), contains('Há um número errado no tabuleiro'));
        expect(panelText(tester), isNot(matches(r'\d')));
        expect(read(tester, h).session.board, before.board);
        await tester.tap(find.text('Agora não'));
        await tester.pumpAndSettle();
        expect(read(tester, h).session.hintsUsed, 0);
      }

      await press(tester, GameToolbar.hintKey);
      await press(tester, HintPanel.nextKey);
      expect(painter(tester).hint!.pattern, [23]);
      await press(tester, HintPanel.showKey);
      expect(read(tester, h).session.board[23].value, 6);
      expect(read(tester, h).session.hintsUsed, 1);

      // Sem erro, volta a ser direta.
      await tapCell(tester, 1);
      await press(tester, GameToolbar.hintKey);
      expect(find.byType(HintPanel), findsNothing);
      expect(read(tester, h).session.board[1].value, 6);
    });

    testWidgets('dica direta, destaque ligado: corrige na hora', (
      tester,
    ) async {
      final h = await open(
        tester,
        withMistake(),
        settings: const Settings(explainHints: false),
      );
      await press(tester, GameToolbar.hintKey);
      expect(find.byType(HintPanel), findsNothing);
      expect(read(tester, h).session.board[23].value, 6);
    });

    testWidgets('destaque ligado: diz onde; ao fechar, a célula fica '
        'selecionada', (tester) async {
      final h = await open(tester, withMistake());
      await press(tester, GameToolbar.hintKey);
      expect(panelText(tester), contains('O 8 na linha 3, coluna 6'));
      expect(painter(tester).hint!.pattern, [23]);
      expect(find.byKey(HintPanel.nextKey), findsNothing);
      await press(tester, HintPanel.closeKey);
      expect(read(tester, h).selected, 23);
      expect(read(tester, h).session.hintsUsed, 0);
    });
  });

  testWidgets('XY-Chain: letras, linha e texto com as letras', (tester) async {
    await open(tester, xyChainGame());
    await press(tester, GameToolbar.hintKey);
    await press(tester, HintPanel.nextKey);
    final marks = painter(tester).hint!;
    expect(marks.lettered && marks.linked, isTrue);
    expect(marks.pattern, [2, 20, 23, 77]);
    expect(
      panelText(tester),
      contains('A = 1, B = 6, C = 3, D = 2'.replaceAll(' = ', '\u00a0=\u00a0')),
    );
  });

  testWidgets('partida antiga com contradição: avisa que é hipótese', (
    tester,
  ) async {
    await open(tester, contradictionGame());
    await press(tester, GameToolbar.hintKey);
    expect(panelText(tester), contains('não uma técnica comum'));
    await press(tester, HintPanel.nextKey);
    expect(panelText(tester), contains('teste de hipótese'));
  });

  testWidgets('leitor de tela: o foco vai ao texto, que diz letras e riscos', (
    tester,
  ) async {
    final focused = <int>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler(
      SystemChannels.accessibility,
      (message) async {
        final event = message! as Map<Object?, Object?>;
        if (event['type'] == 'focus') focused.add(event['nodeId']! as int);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            SystemChannels.accessibility,
            null,
          ),
    );
    await open(tester, xyChainGame());
    await press(tester, GameToolbar.hintKey);
    await press(tester, HintPanel.nextKey);
    final text = find.semantics.byLabel(
      RegExp(
        r'^XY-Chain\. Passo 1 de 2\. .*Letras: A, linha 1, coluna 3; .*'
        r'Riscados: 2 na linha 1, coluna 6\.$',
      ),
    );
    expect(text, findsOne);
    expect(focused, hasLength(2));
    expect(focused.last, text.evaluate().single.id);
    // As marcas do tabuleiro também são ditas, casa a casa.
    expect(
      find.semantics.byLabel(
        'Linha 1, coluna 3: vazia, marcada com A na dica, pode ser 1 e 2',
      ),
      findsOne,
    );
    expect(
      find.semantics.byLabel(RegExp(r'^Linha 1, coluna 6: .*riscado: 2$')),
      findsOne,
    );
    // O teclado escondido não é lido.
    expect(find.semantics.byLabel(RegExp('^Número 1')), findsNothing);
  });

  for (final language in [AppLanguage.english, AppLanguage.portugueseBrazil]) {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      for (final size in const [Size(360, 640), Size(390, 844)]) {
        testWidgets('fonte 2x cabe: ${language.name} ${theme.name} $size', (
          tester,
        ) async {
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await open(
            tester,
            xyChainGame(),
            settings: Settings(language: language, theme: theme),
            size: size,
          );
          await press(tester, GameToolbar.hintKey);
          await press(tester, HintPanel.nextKey);
          expect(tester.takeException(), isNull);
          // O texto rola até o fim, com os botões sempre à vista.
          final text = find.byKey(HintPanel.textKey);
          await tester.drag(
            find.byType(SingleChildScrollView),
            const Offset(0, -3000),
          );
          await tester.pumpAndSettle();
          final panel = tester.getRect(find.byType(HintPanel));
          final next = tester.getRect(find.byKey(HintPanel.nextKey));
          expect(next.bottom, lessThanOrEqualTo(panel.bottom));
          expect(next.height, greaterThanOrEqualTo(48));
          expect(tester.getRect(text).bottom, lessThanOrEqualTo(next.top));
          // Sobra lugar para ler pelo menos duas linhas por vez.
          expect(next.top - panel.top, greaterThan(100));
        });
      }
    }
  }
}
