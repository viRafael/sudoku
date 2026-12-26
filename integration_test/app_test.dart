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
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/main.dart' as app;
import 'package:sudoku/presentation/screens/completion_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/hint_panel.dart';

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
