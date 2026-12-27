import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app/app.dart';
import 'package:sudoku/app/providers.dart';
import 'package:sudoku/data/services/engine_technique_finder.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/usecases/find_hint.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/screens/completion_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/hint_panel.dart';
import 'package:sudoku_engine/sudoku_engine.dart' show Solver;

import '../tool/hint_lab/boards.dart';
import '../tool/hint_lab/device_check.dart';
import '../tool/hint_lab/hint_lab.dart';
import 'support/fakes.dart';

Future<void> _pump(WidgetTester tester, Settings settings) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...appOverrides(
          games: FakeGameRepository(),
          settingsRepository: FakeSettingsRepository(),
          stats: FakeStatsRepository(),
          daily: FakeDailyRepository(),
          duels: FakeDuelRepository(),
          settings: settings,
          saved: null,
        ),
        ...hintLabOverrides,
      ],
      child: const SudokuApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

String _panel(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(HintPanel.textKey)).textSpan!.toPlainText();

void main() {
  const pt = Settings(language: AppLanguage.portugueseBrazil);

  test('há uma partida válida para cada técnica, e ela é o próximo passo', () {
    expect(labBoards.keys, unorderedEquals(HintTechnique.values));
    for (final technique in HintTechnique.values) {
      final s = labGame(technique);
      final givens = [
        for (final c in s.board.cells)
          if (c.isGiven) c.value else 0,
      ];
      expect(const Solver().countSolutions(givens), 1, reason: technique.name);
      expect(const Solver().solve(givens), s.solution, reason: technique.name);
      expect(s.mistakes, 0);
      final hint = const FindHint(EngineTechniqueFinder())(s)! as LogicHint;
      expect(hint.steps.first.technique, technique);
    }
  });

  testWidgets('as 19 partidas abrem e mostram a dica da técnica', (
    tester,
  ) async {
    await _pump(tester, pt);
    final l = lookupAppLocalizations(const Locale('pt', 'BR'));
    for (final technique in HintTechnique.values) {
      await _tap(tester, HintLabHome.buttonKey);
      await _tap(tester, HintLabPage.techniqueKey(technique));
      expect(find.byType(GameScreen), findsOneWidget);
      await _tap(tester, GameToolbar.hintKey);
      expect(_panel(tester), startsWith(l.hintTechnique(technique.name)));
      while (find.byKey(HintPanel.nextKey).evaluate().isNotEmpty) {
        await _tap(tester, HintPanel.nextKey);
      }
      await _tap(tester, HintPanel.showKey);
      expect(find.byType(CompletionScreen), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(HomeScreen.continueKey), findsOneWidget);
    }
  });

  testWidgets('a partida extra tem um número errado', (tester) async {
    await _pump(tester, pt.copyWith(highlightErrors: false));
    await _tap(tester, HintLabHome.buttonKey);
    await _tap(tester, HintLabPage.mistakeKey);
    await _tap(tester, GameToolbar.hintKey);
    expect(_panel(tester), startsWith('Há um número errado no tabuleiro'));
  });

  test('nada das partidas de teste entra no app oficial', () {
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      expect(source, isNot(contains('hint_lab')), reason: file.path);
      expect(source, isNot(contains(HintLabHome.title)), reason: file.path);
      expect(source, isNot(contains(DeviceCheckPage.title)), reason: file.path);
      expect(source, isNot(contains("import '../")), reason: file.path);
    }
    final release = File('.github/workflows/release.yml').readAsStringSync();
    expect(release, isNot(contains('hint_lab')));
    expect(release, isNot(contains('ORG_GRADLE_PROJECT')));
    // O leitor de QR só entra a pedido dos apps de teste.
    final main = File('android/app/src/main/AndroidManifest.xml');
    expect(main.readAsStringSync(), isNot(contains('CAMERA')));
  });
}
