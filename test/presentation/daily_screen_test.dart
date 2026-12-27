import 'dart:convert';
import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/daily_progress.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/screens/completion_screen.dart';
import 'package:sudoku/presentation/screens/daily_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/number_pad.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

const Settings _portuguese = Settings(language: AppLanguage.portugueseBrazil);

Future<void> _open(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(HomeScreen.dailyKey));
  await tester.tap(find.byKey(HomeScreen.dailyKey));
  await tester.pumpAndSettle();
  expect(find.byType(DailyScreen), findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> _play(WidgetTester tester, Difficulty d) =>
    _tap(tester, DailyScreen.levelKey(d));

/// Põe o último número do tabuleiro de `FakeDailySource`.
Future<void> _finish(WidgetTester tester) async {
  await tapCell(tester, 2);
  await tester.tap(find.byKey(NumberPad.keyFor(4)));
  await tester.pumpAndSettle();
  expect(find.byType(CompletionScreen), findsOneWidget);
}

Finder _inLevel(Difficulty d, String text) => find.descendant(
  of: find.byKey(DailyScreen.levelKey(d)),
  matching: find.text(text),
);

void _hideAndShow(WidgetTester tester) => [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
  AppLifecycleState.hidden,
  AppLifecycleState.inactive,
  AppLifecycleState.resumed,
].forEach(tester.binding.handleAppLifecycleStateChanged);

void main() {
  final today = DailyDate(2026, 12, 27);

  testWidgets('do início ao calendário, jogar, concluir e voltar', (
    tester,
  ) async {
    final h = Harness(saved: newSession(), settings: _portuguese);
    await h.pump(tester);
    expect(h.dailyRepo.loads, 0, reason: 'o início não lê o diário');
    await _open(tester);
    expect(find.text('Dezembro de 2026'), findsOneWidget);
    expect(find.text('Domingo, 27 de dezembro'), findsOneWidget);

    await _play(tester, Difficulty.hard);
    expect(find.byType(GameScreen), findsOneWidget);
    expect(find.text('Desafio diário · 27 de dezembro'), findsOneWidget);
    expect(h.dailySource.requested, [DailyPuzzle(today, Difficulty.hard)]);
    h.clock.advance(const Duration(minutes: 7));
    await _finish(tester);
    expect(find.text('07:00'), findsOneWidget);
    expect(find.byKey(CompletionScreen.newGameKey), findsNothing);

    await _tap(tester, CompletionScreen.calendarKey);
    expect(_inLevel(Difficulty.hard, 'Concluído'), findsOneWidget);
    expect(
      h.dailyRepo.progress,
      DailyProgress({
        today: const {Difficulty.hard},
      }),
    );
    // Nível concluído não abre de novo.
    await _play(tester, Difficulty.hard);
    expect(find.byType(DailyScreen), findsOneWidget);
    expect(h.statsRepo.stored[Difficulty.hard].completed, 1);
    expect(
      h.statsRepo.stored[Difficulty.hard].best,
      const Duration(minutes: 7),
    );

    // A partida normal continua onde estava, sem nenhuma gravação.
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byKey(HomeScreen.continueKey), findsOneWidget);
    expect(h.gameRepo.saves, 0);
    expect(h.gameRepo.clears, 0);
  });

  testWidgets('sair guarda a jogada na hora, e a linha vira Continuar', (
    tester,
  ) async {
    final h = Harness();
    await h.pump(tester);
    await _open(tester);
    await _play(tester, Difficulty.easy);
    await tester.tap(find.byKey(GameToolbar.pencilKey));
    await tapCell(tester, 2);
    await tester.tap(find.byKey(NumberPad.keyFor(4)));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.binding.handlePopRoute(); // botão voltar do Android
    await tester.pump();
    final repo = h.dailyRepo.gameOf(DailyPuzzle(today, Difficulty.easy));
    expect(repo.stored!.board[2].hasNotes, isTrue, reason: 'antes dos 400 ms');
    await tester.pumpAndSettle();
    expect(find.byType(DailyScreen), findsOneWidget);
    expect(_inLevel(Difficulty.easy, 'Continue'), findsOneWidget);

    await _play(tester, Difficulty.easy);
    expect(h.dailySource.requested, hasLength(1));
    expect(find.byKey(GameScreen.resumeKey), findsNothing, reason: 'já corre');
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
  });

  testWidgets('atravessar a meia-noite marca o dia em que a partida abriu', (
    tester,
  ) async {
    final h = Harness();
    await h.pump(tester);
    await _open(tester);
    await _play(tester, Difficulty.easy);
    h.today.date = DailyDate(2026, 12, 28);
    await _finish(tester);
    await _tap(tester, CompletionScreen.calendarKey);
    expect(h.dailyRepo.progress.on(today), {Difficulty.easy});
    expect(h.dailyRepo.progress.on(DailyDate(2026, 12, 28)), isEmpty);
    // O calendário mostra o dia jogado, e o novo já abre.
    expect(find.text('Sunday, December 27'), findsOneWidget);
    expect(_inLevel(Difficulty.easy, 'Completed'), findsOneWidget);
    await _tap(tester, DailyScreen.dayKey(DailyDate(2026, 12, 28)));
    expect(find.text('Monday, December 28'), findsOneWidget);
  });

  testWidgets('o dia vira com o app fora da tela', (tester) async {
    final h = Harness();
    await h.pump(tester);
    await _open(tester);
    h.today.date = DailyDate(2027, 1, 1);
    _hideAndShow(tester);
    await tester.pumpAndSettle();
    expect(find.text('January 2027'), findsOneWidget);
    expect(find.text('Friday, January 1'), findsOneWidget);

    // Quem escolheu outro dia continua nele.
    await _tap(tester, DailyScreen.previousKey);
    await _tap(tester, DailyScreen.dayKey(DailyDate(2026, 12, 5)));
    h.today.date = DailyDate(2027, 1, 2);
    _hideAndShow(tester);
    await tester.pumpAndSettle();
    expect(find.text('Saturday, December 5'), findsOneWidget);
  });

  testWidgets('data para trás: nada é apagado, e o futuro fecha', (
    tester,
  ) async {
    final h = Harness();
    final done = DailyProgress({
      today: const {Difficulty.easy},
    });
    h.dailyRepo.progress = done;
    await h.pump(tester);
    await _open(tester);
    h.today.date = DailyDate(2026, 12, 10);
    _hideAndShow(tester);
    await tester.pumpAndSettle();
    expect(find.text('Thursday, December 10'), findsOneWidget);
    await _tap(tester, DailyScreen.dayKey(today));
    expect(find.text('Thursday, December 10'), findsOneWidget);
    expect(h.dailyRepo.progress, done);

    // Antes do primeiro desafio: só o aviso da data.
    h.today.date = DailyDate(2020, 1, 1);
    _hideAndShow(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('Check the date'), findsOneWidget);
    expect(find.byKey(DailyScreen.levelKey(Difficulty.easy)), findsNothing);
    h.today.date = today;
    _hideAndShow(tester);
    await tester.pumpAndSettle();
    expect(_inLevel(Difficulty.easy, 'Completed'), findsOneWidget);
  });

  testWidgets('meses: do lançamento ao atual, e dias passados abrem', (
    tester,
  ) async {
    final h = Harness();
    h.today.date = DailyDate(2027, 2, 3);
    await h.pump(tester);
    await _open(tester);
    expect(find.byTooltip('Next month'), findsNothing);
    await _tap(tester, DailyScreen.previousKey);
    await _tap(tester, DailyScreen.previousKey);
    expect(find.text('December 2026'), findsOneWidget);
    expect(find.byTooltip('Previous month'), findsNothing);
    await _tap(tester, DailyScreen.dayKey(DailyDate(2026, 12, 8)));
    await _play(tester, Difficulty.expert);
    expect(h.dailySource.requested, [
      DailyPuzzle(DailyDate(2026, 12, 8), Difficulty.expert),
    ]);
    // Ao voltar, o calendário continua no dia escolhido.
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday, December 8'), findsOneWidget);
  });

  testWidgets('falha ao gerar: avisa, tenta de novo e volta', (tester) async {
    final h = Harness();
    h.dailySource.fail = true;
    await h.pump(tester);
    await _open(tester);
    await _play(tester, Difficulty.easy);
    expect(find.text("Couldn't open this board."), findsOneWidget);
    h.dailySource.fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
  });

  testWidgets('dias ilegíveis: o aviso aparece uma vez', (tester) async {
    final h = Harness();
    h.dailyRepo.progress = DailyProgress(const {}, true);
    await h.pump(tester);
    await _open(tester);
    expect(find.textContaining('started over'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await _open(tester);
    expect(find.textContaining('started over'), findsNothing);
  });

  testWidgets('falha ao ler os dias: avisa e deixa jogar', (tester) async {
    final h = Harness();
    h.dailyRepo.fail = true;
    await h.pump(tester);
    await _open(tester);
    expect(find.textContaining("Couldn't read"), findsOneWidget);
    await _play(tester, Difficulty.easy);
    expect(find.byType(GameScreen), findsOneWidget);
  });

  testWidgets(
    'aberta com o app fora da tela, o tempo só corre quando ela aparece',
    (tester) async {
      final h = Harness();
      await h.pump(tester);
      await _open(tester);
      await tester.tap(find.byKey(DailyScreen.levelKey(Difficulty.easy)));
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump(const Duration(seconds: 1));
      h.clock.advance(const Duration(hours: 1));
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('00:00'), findsOneWidget);
      expect(
        h.container(tester).read(gameControllerProvider),
        isNull,
        reason: 'o controlador da partida normal não sabe do diário',
      );
    },
  );

  testWidgets('leitor de tela: cada dia se apresenta por inteiro', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final h = Harness(settings: _portuguese);
    h.dailyRepo.progress = DailyProgress({
      DailyDate(2026, 12, 23): const {Difficulty.easy, Difficulty.expert},
      today: const {Difficulty.easy},
    });
    await h.pump(tester);
    await _open(tester);
    Matcher day(String label, {required bool open, bool selected = false}) =>
        isSemantics(
          label: label,
          isButton: true,
          hasEnabledState: true,
          isEnabled: open,
          hasTapAction: open,
          hasSelectedState: true,
          isSelected: selected,
        );
    SemanticsNode node(int d) => tester.getSemantics(
      find.byKey(DailyScreen.dayKey(DailyDate(2026, 12, d))),
    );
    expect(node(22), day('22 de dezembro', open: true));
    expect(node(23), day('23 de dezembro, 2 de 4 concluídos', open: true));
    expect(
      node(27),
      day(
        'hoje, 27 de dezembro, 1 de 4 concluídos',
        open: true,
        selected: true,
      ),
    );
    expect(node(28), day('28 de dezembro', open: false));
    expect(find.bySemanticsLabel(RegExp(r'^Fácil\sConcluído$')), findsOne);
    // Escolher pelo leitor de tela.
    tester.semantics.tap(
      find.semantics.byLabel('23 de dezembro, 2 de 4 concluídos'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Quarta-feira, 23 de dezembro'), findsOneWidget);
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  test('nenhum texto do app fala de sequência ou de dias perdidos', () {
    final banned = RegExp(
      'sequ[êe]nci|seguidos|consecutiv|perdid|perdeu|faltou|recorde|ofensiva|'
      'streak|in a row|missed|lost|skipped|trophy|troféu|conquista|medalh',
      caseSensitive: false,
    );
    for (final language in ['pt', 'en']) {
      final arb = jsonDecode(
        File('lib/l10n/app_$language.arb').readAsStringSync(),
      ) as Map<String, Object?>;
      for (final MapEntry(:key, :value) in arb.entries) {
        if (key.startsWith('@')) continue;
        expect(value, isNot(matches(banned)), reason: '$language: $key');
      }
    }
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
        h.dailyRepo
          ..progress = DailyProgress({
            today: const {Difficulty.easy, Difficulty.medium, Difficulty.hard},
            DailyDate(2026, 12, 20): Difficulty.values.toSet(),
          })
          ..gameOf(DailyPuzzle(today, Difficulty.expert)).stored =
              almostSolved();
        await h.pump(tester);
        tester.view.physicalSize = const Size(360, 720);
        await tester.pumpAndSettle();
        await _open(tester);
        expect(tester.takeException(), isNull);
        // Cada dia continua com área de toque de 48 de altura ou mais.
        final cell = tester.getSize(find.byKey(DailyScreen.dayKey(today)));
        expect(cell.height, greaterThanOrEqualTo(48));
        await _play(tester, Difficulty.expert);
        expect(find.byType(GameScreen), findsOneWidget);
        await tester.tap(find.byIcon(Icons.pause));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(GameScreen.resumeKey));
        await tester.pumpAndSettle();
        await _finish(tester);
        await _tap(tester, CompletionScreen.calendarKey);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
