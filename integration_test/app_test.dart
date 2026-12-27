// Fluxos completos num aparelho ou emulador, com os plugins, o arquivo salvo e
// o Isolate de verdade.
//
//   flutter test integration_test
//
// A morte do processo fica em tool/e2e/kill_and_resume.py: um teste não pode
// matar o app em que está rodando.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sudoku/data/repositories/file_daily_repository.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/services/engine_daily_source.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/main.dart' as app;
import 'package:sudoku/presentation/screens/completion_screen.dart';
import 'package:sudoku/presentation/screens/daily_screen.dart';
import 'package:sudoku/presentation/screens/duel_page.dart';
import 'package:sudoku/presentation/screens/duel_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/hint_panel.dart';
import 'package:sudoku/presentation/widgets/qr_view.dart';

import '../test/support/daily_reference.dart';

Future<File> _savedGame() async {
  final dir = await getApplicationDocumentsDirectory();
  return File('${dir.path}/${FileGameRepository.fileName}');
}

/// Abre o app do zero: repositórios e estado novos, lendo o que está no disco.
Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await app.main();
  await _waitFor(tester, find.byType(HomeScreen));
}

/// Espera [finder] aparecer: gerar a partida e gravar levam tempo real.
Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) {
      await tester.pumpAndSettle();
      return;
    }
  }
  fail('não apareceu em 10 s: $finder');
}

/// Pede uma dica e coloca o número.
Future<void> _hint(WidgetTester tester) async {
  await tester.tap(find.byKey(GameToolbar.hintKey));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(HintPanel.showKey));
  await tester.pumpAndSettle();
}

Future<void> _start(WidgetTester tester) async {
  await tester.tap(find.byKey(HomeScreen.levelKey(Difficulty.easy)));
  await _waitFor(tester, find.byType(GameScreen));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    final file = await _savedGame();
    if (file.existsSync()) file.deleteSync();
  });

  testWidgets('início, partida, voltar ao início e Continuar', (tester) async {
    await _open(tester);
    expect(find.byKey(HomeScreen.continueKey), findsNothing);
    await _start(tester);
    await _hint(tester);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await _waitFor(tester, find.byKey(HomeScreen.continueKey));
    await tester.tap(find.byKey(HomeScreen.continueKey));
    await _waitFor(tester, find.byKey(GameScreen.pauseKey));
  });

  // Passa pelo canal nativo: sem o relógio do aparelho, o duelo não começa.
  testWidgets('duelo: convite com QR, contagem e tabuleiro', (tester) async {
    await _open(tester);
    await tester.tap(find.byKey(HomeScreen.duelKey));
    await _waitFor(tester, find.byKey(DuelScreen.scanKey));
    await tester.tap(find.byKey(DuelScreen.createKey(Difficulty.easy)));
    await _waitFor(tester, find.byType(QrView));
    await tester.scrollUntilVisible(find.byKey(DuelPage.readyKey), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(DuelPage.readyKey));
    await _waitFor(tester, find.byKey(GameScreen.giveUpKey));
    expect(find.byKey(GameScreen.pauseKey), findsNothing);
  });

  testWidgets('reabrir o app lê a partida do disco', (tester) async {
    await _open(tester);
    await _start(tester);
    await _hint(tester);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await _waitFor(tester, find.byKey(HomeScreen.continueKey));
    await tester.pump(const Duration(seconds: 1));
    expect((await _savedGame()).existsSync(), isTrue);

    await _open(tester);
    await tester.tap(find.byKey(HomeScreen.continueKey));
    await _waitFor(tester, find.byKey(GameScreen.pauseKey));
    // O histórico voltou: a dica pode ser desfeita.
    final undo = tester.getSemantics(find.byKey(GameToolbar.undoKey));
    expect(undo, isSemantics(isEnabled: true, hasEnabledState: true));
  });

  testWidgets('os tabuleiros fixos do diário são os mesmos neste aparelho', (
    tester,
  ) async {
    for (final (date, level, _, givens) in dailyBoards) {
      final puzzle = DailyPuzzle(DailyDate.tryParse(date)!, level);
      final board = await const EngineDailySource().generate(puzzle);
      expect(board.givens.join(), givens, reason: '$puzzle');
    }
  });

  testWidgets('diário: jogar, reabrir o app, continuar e concluir, sem tocar '
      'na partida normal', (tester) async {
    final documents = await getApplicationDocumentsDirectory();
    final marks = File('${documents.path}/${FileDailyRepository.fileName}');
    final games = Directory('${documents.path}/daily');
    if (marks.existsSync()) marks.deleteSync();
    if (games.existsSync()) games.deleteSync(recursive: true);

    await _open(tester);
    await _start(tester);
    await _hint(tester);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await _waitFor(tester, find.byKey(HomeScreen.dailyKey));
    await tester.pump(const Duration(seconds: 1));
    final normal = (await _savedGame()).readAsBytesSync();

    // O celular pode estar antes do primeiro dia; o teste usa a data real.
    Future<void> openToday() async {
      await tester.tap(find.byKey(HomeScreen.dailyKey));
      await _waitFor(tester, find.byType(DailyScreen));
      final row = find.byKey(DailyScreen.levelKey(Difficulty.easy));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await _waitFor(tester, find.byType(GameScreen));
    }

    await openToday();
    await _hint(tester);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await _waitFor(tester, find.byType(DailyScreen));
    expect(games.listSync(), hasLength(1));

    await _open(tester);
    await openToday();
    final undo = tester.getSemantics(find.byKey(GameToolbar.undoKey));
    expect(undo, isSemantics(isEnabled: true, hasEnabledState: true));
    for (var i = 0; i < 50; i++) {
      if (find.byKey(GameToolbar.hintKey).evaluate().isEmpty) break;
      await _hint(tester);
    }
    await _waitFor(tester, find.byKey(CompletionScreen.calendarKey));
    await tester.pump(const Duration(seconds: 1));
    expect(games.listSync(), isEmpty);
    expect(marks.readAsStringSync(), endsWith(':1}}'));
    expect((await _savedGame()).readAsBytesSync(), normal);
  });

  testWidgets('concluir apaga a partida salva', (tester) async {
    await _open(tester);
    await _start(tester);
    // No Fácil há no máximo 45 casas vazias.
    for (var i = 0; i < 50; i++) {
      if (find.byKey(GameToolbar.hintKey).evaluate().isEmpty) break;
      await _hint(tester);
    }
    await _waitFor(tester, find.byType(CompletionScreen));
    await tester.pump(const Duration(seconds: 1));
    expect((await _savedGame()).existsSync(), isFalse);
    await _open(tester);
    expect(find.byKey(HomeScreen.continueKey), findsNothing);
  });
}
