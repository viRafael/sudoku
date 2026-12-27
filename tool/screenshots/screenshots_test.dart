// Gera capturas de todas as telas, nos dois temas e idiomas, com a fonte
// Roboto (o teste padrão usa uma fonte de blocos). Fica fora de `test/`
// para não rodar no CI.
//
//   flutter test tool/screenshots --update-goldens
//
// Saída em tool/screenshots/out (ignorada pelo Git).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/daily_progress.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/entities/duel_code.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/usecases/place_number.dart';
import 'package:sudoku/domain/usecases/toggle_note.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/screens/daily_screen.dart';
import 'package:sudoku/presentation/screens/duel_page.dart';
import 'package:sudoku/presentation/screens/duel_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/screens/modes_screen.dart';
import 'package:sudoku/presentation/screens/settings_screen.dart';
import 'package:sudoku/presentation/screens/training_screen.dart';
import 'package:sudoku/presentation/screens/variant_screen.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/hint_panel.dart';
import 'package:sudoku/presentation/widgets/number_pad.dart';

import '../../test/support/app_harness.dart';
import '../../test/support/fakes.dart';
import '../../test/support/hint_boards.dart';

Future<void> _loadFonts() async {
  final flutterRoot =
      Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/development/flutter';
  final dir = '$flutterRoot/bin/cache/artifacts/material_fonts';
  ByteData read(String f) =>
      ByteData.sublistView(File('$dir/$f').readAsBytesSync());
  for (final family in ['Roboto', 'FlutterTest', 'Ahem']) {
    final loader = FontLoader(family);
    for (final f in ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold']) {
      loader.addFont(Future.syncValue(read('$f.ttf')));
    }
    await loader.load();
  }
  await (FontLoader(
    'MaterialIcons',
  )..addFont(Future.syncValue(read('MaterialIcons-Regular.otf')))).load();
}

Future<void> _shot(WidgetTester tester, String name) =>
    expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));

/// Partida no meio: um número certo, um errado, rascunhos e seleção.
GameSession _midGame() {
  var s = newSession();
  s = const PlaceNumber()(s, 2, 4);
  s = const PlaceNumber()(s, 3, 5);
  s = const ToggleNote()(s, 10, 2);
  s = const ToggleNote()(s, 10, 7);
  s = const ToggleNote()(s, 11, 2);
  s = const ToggleNote()(s, 11, 4);
  s = const ToggleNote()(s, 11, 6);
  return s;
}

/// Um pouco de cada caso: nível com tempos, nível só com dicas e níveis vazios.
GameStats _stats() {
  var s = GameStats();
  void add(Difficulty d, int seconds, {int hints = 0}) {
    s = s.record(
      GameSession.start(
        difficulty: d,
        givens: List.of(puzzleSolution)..[s.recent.length] = 0,
        solution: puzzleSolution,
      ).copyWith(
        elapsed: Duration(seconds: seconds),
        hintsUsed: hints,
      ),
    );
  }

  add(Difficulty.easy, 190);
  add(Difficulty.easy, 414);
  add(Difficulty.medium, 903);
  add(Difficulty.medium, 4210);
  add(Difficulty.hard, 1200, hints: 2);
  return s;
}

Duel _duel(
  int n, {
  DuelRole role = DuelRole.host,
  Difficulty level = Difficulty.hard,
  DuelResult? mine,
  DuelResult? theirs,
  DuelScore score = (mine: 0, theirs: 0),
  bool unseen = false,
}) => Duel(
  id: '$n' * 16,
  role: role,
  level: level,
  givens: puzzleGivens,
  mine: mine,
  theirs: theirs,
  score: score,
  unseen: unseen,
);

DuelResult _result(int seconds, int mistakes, {bool gaveUp = false}) =>
    DuelResult(
      time: Duration(seconds: seconds),
      mistakes: mistakes,
      gaveUp: gaveUp,
    );

/// Os duelos das capturas, pelo número: um para cada tela.
final List<Duel> _duels = [
  _duel(1),
  _duel(2, role: DuelRole.guest, level: Difficulty.medium),
  _duel(3, mine: _result(754, 2)),
  _duel(
    4,
    mine: _result(718, 0),
    theirs: _result(754, 2),
    score: (mine: 1, theirs: 1),
    unseen: true,
  ),
  _duel(5, mine: _result(900, 1), theirs: _result(754, 2), unseen: true),
  _duel(6, mine: _result(754, 1), theirs: _result(754, 2), unseen: true),
  _duel(
    7,
    mine: _result(86400, 0, gaveUp: true),
    unseen: true,
    level: Difficulty.expert,
  ),
];

Future<void> _openGame(WidgetTester tester) async {
  await tester.tap(find.byKey(HomeScreen.continueKey));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadFonts);

  for (final lang in [AppLanguage.portugueseBrazil, AppLanguage.english]) {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      final settings = Settings(language: lang, theme: theme);
      final tag = '${lang == AppLanguage.english ? 'en' : 'pt'}_${theme.name}';

      testWidgets('$tag inicio', (tester) async {
        await Harness(settings: settings).pump(tester);
        await _shot(tester, '${tag}_01_inicio_sem_partida');
      });

      testWidgets('$tag inicio com partida e descarte', (tester) async {
        await Harness(saved: _midGame(), settings: settings).pump(tester);
        await _shot(tester, '${tag}_02_inicio_com_partida');
        await tester.tap(find.byKey(HomeScreen.levelKey(Difficulty.hard)));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_03_confirmar_descarte');
      });

      testWidgets('$tag modos e treino', (tester) async {
        await Harness(settings: settings).pump(tester);
        await tester.tap(find.byKey(HomeScreen.modesKey));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_50_modos');
        await tester.tap(find.byKey(ModesScreen.modeKey(GameMode.training)));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_51_treino');
        await tester.tap(
          find.byKey(TrainingScreen.techniqueKey(HintTechnique.xWing)),
        );
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_52_treino_explicacao');
      });

      for (final mode in [GameMode.mini, GameMode.diagonal]) {
        testWidgets('$tag modo ${mode.name}', (tester) async {
          await Harness(settings: settings).pump(tester);
          Future<void> tap(Key key) async {
            await tester.tap(find.byKey(key));
            await tester.pumpAndSettle();
          }

          await tap(HomeScreen.modesKey);
          await tap(ModesScreen.modeKey(mode));
          await _shot(tester, '${tag}_60_${mode.name}');
          await tap(VariantScreen.levelKey(Difficulty.medium));
          final c = ProviderScope.containerOf(
            tester.element(find.byType(GameScreen)),
          ).read(gameControllerProvider.notifier)..fillNotes();
          await tapCell(tester, 0);
          await tester.pumpAndSettle();
          await _shot(tester, '${tag}_61_${mode.name}_jogo');
          c.undo();
          await tap(GameToolbar.hintKey);
          await tap(HintPanel.nextKey);
          await _shot(tester, '${tag}_62_${mode.name}_dica');
        });
      }

      testWidgets('$tag estatisticas', (tester) async {
        final h = Harness(settings: settings);
        await h.pump(tester);
        await tester.tap(find.byKey(HomeScreen.statsKey));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_25_estatisticas_vazias');
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();
        h.statsRepo.stored = _stats();
        await tester.tap(find.byKey(HomeScreen.statsKey));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_26_estatisticas');
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final small in [false, true]) {
          if (small) tester.view.physicalSize = const Size(360, 720);
          await tester.pumpAndSettle();
          final size = small ? '_360x720' : '';
          await _shot(tester, '${tag}_27_estatisticas_fonte_2x$size');
        }
        await tester.drag(find.byType(ListView), const Offset(0, -2000));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_28_estatisticas_fonte_2x_fim');
      });

      for (final large in [false, true]) {
        final size = large ? '_fonte_2x' : '';
        testWidgets('$tag diario$size', (tester) async {
          final h = Harness(settings: settings);
          final today = h.today.date;
          h.dailyRepo
            ..progress = DailyProgress({
              DailyDate(2026, 12, 23): const {Difficulty.easy, Difficulty.hard},
              DailyDate(2026, 12, 25): Difficulty.values.toSet(),
              today: const {Difficulty.easy},
            })
            ..gameOf(DailyPuzzle(today, Difficulty.medium)).stored = _midGame();
          Future<void> tap(Key key) async {
            await tester.ensureVisible(find.byKey(key));
            await tester.pumpAndSettle();
            await tester.tap(find.byKey(key));
            await tester.pumpAndSettle();
          }

          await h.pump(tester);
          if (large) {
            tester.platformDispatcher.textScaleFactorTestValue = 2;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
            tester.view.physicalSize = const Size(360, 720);
            await tester.pumpAndSettle();
          }
          await tap(HomeScreen.dailyKey);
          await _shot(tester, '${tag}_30_diario_calendario$size');
          if (large) {
            await tester.drag(find.byType(ListView), const Offset(0, -2000));
            await tester.pumpAndSettle();
            await _shot(tester, '${tag}_31_diario_niveis$size');
          }
          await tap(DailyScreen.levelKey(Difficulty.medium));
          await tapCell(tester, 40);
          await tester.pumpAndSettle();
          await _shot(tester, '${tag}_32_diario_jogo$size');
          await tester.tap(find.byIcon(Icons.arrow_back));
          await tester.pumpAndSettle();
          await tap(DailyScreen.levelKey(Difficulty.expert));
          h.clock.advance(const Duration(minutes: 12, seconds: 34));
          await tapCell(tester, 2);
          await tester.tap(find.byKey(NumberPad.keyFor(4)));
          await tester.pumpAndSettle();
          await _shot(tester, '${tag}_33_diario_conclusao$size');
        });
      }

      for (final scale in [1.0, 2.0]) {
        final size = scale == 1 ? '' : '_2x';
        testWidgets('$tag duelo$size', (tester) async {
          if (scale != 1) {
            tester.platformDispatcher.textScaleFactorTestValue = scale;
            addTearDown(
              tester.platformDispatcher.clearTextScaleFactorTestValue,
            );
          }
          final h = Harness(settings: settings);
          h.duelRepo.book = DuelBook(duels: _duels);
          h.statsRepo.stored = _stats()
              .recordDuel(_duels[3])
              .recordDuel(_duels[4]);
          await h.pump(tester);
          if (scale != 1) {
            tester.view.physicalSize = const Size(360, 720);
            await tester.pumpAndSettle();
          }
          Future<void> tap(Finder finder) async {
            if (finder.evaluate().isEmpty) {
              await tester.scrollUntilVisible(
                finder,
                200,
                scrollable: find.byType(Scrollable).last,
              );
            }
            await tester.ensureVisible(finder);
            await tester.pumpAndSettle();
            await tester.tap(finder);
            await tester.pumpAndSettle();
          }

          // Com a fonte ampliada, a tela rola: mostra também o fim dela.
          Future<void> shots(String name) async {
            await _shot(tester, '${tag}_21_duelo_$name$size');
            final page = tester.state<ScrollableState>(
              find.byType(Scrollable).last,
            );
            if (page.position.maxScrollExtent == 0) return;
            page.position.jumpTo(page.position.maxScrollExtent);
            await tester.pumpAndSettle();
            await _shot(tester, '${tag}_21_duelo_${name}_fim$size');
            page.position.jumpTo(0);
            await tester.pumpAndSettle();
          }

          await tester.tap(find.byKey(HomeScreen.duelKey));
          await tester.pumpAndSettle();
          await shots('a_lista');
          for (final (n, name) in [
            (1, 'b_convite'),
            (2, 'c_recebido'),
            (3, 'f_aguardando'),
            (4, 'g_venceu'),
            (5, 'h_outra_venceu'),
            (6, 'i_empate'),
            (7, 'j_prazo'),
          ]) {
            await tap(find.byKey(DuelScreen.duelKey('$n' * 16)));
            await shots(name);
            await tester.tap(find.byIcon(Icons.arrow_back));
            await tester.pumpAndSettle();
          }
          await tap(find.byKey(DuelScreen.duelKey('1' * 16)));
          final ready = find.byKey(DuelPage.readyKey);
          await tester.scrollUntilVisible(
            ready,
            200,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.pumpAndSettle();
          await tester.tap(ready);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump(const Duration(milliseconds: 400));
          await _shot(tester, '${tag}_21_duelo_d_contagem$size');
          await h.wait(tester, const Duration(seconds: 3));
          await tester.pump(const Duration(milliseconds: 400));
          await tapCell(tester, 2);
          await tester.tap(find.byKey(NumberPad.keyFor(1)));
          await h.wait(tester, const Duration(seconds: 161));
          await _shot(tester, '${tag}_21_duelo_e_jogo$size');
          await tester.tap(find.byKey(GameScreen.giveUpKey));
          await tester.pumpAndSettle();
          await _shot(tester, '${tag}_21_duelo_e_jogo_desistir$size');
          await tester.tapAt(const Offset(4, 4));
          await tester.pumpAndSettle();
          await tester.tap(find.byIcon(Icons.arrow_back));
          await tester.pumpAndSettle();
          // O aviso de saída some sozinho; sem ele, a tela aparece inteira.
          await h.wait(tester, const Duration(seconds: 6));
          await tester.pumpAndSettle();
          await _shot(tester, '${tag}_21_duelo_k_inicio$size');
          await tester.tap(find.byKey(HomeScreen.statsKey));
          await tester.pumpAndSettle();
          final page = tester.state<ScrollableState>(
            find.byType(Scrollable).last,
          );
          page.position.jumpTo(page.position.maxScrollExtent);
          await tester.pumpAndSettle();
          await _shot(tester, '${tag}_21_duelo_l_estatisticas$size');
        });
      }

      testWidgets('$tag inicio com fonte 2x', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await Harness(saved: _midGame(), settings: settings).pump(tester);
        await _shot(tester, '${tag}_12_inicio_fonte_2x');
      });

      testWidgets('$tag jogo', (tester) async {
        await Harness(saved: _midGame(), settings: settings).pump(tester);
        await _openGame(tester);
        await _shot(tester, '${tag}_04_jogo_sem_selecao');
        await tapCell(tester, 2);
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_05_jogo_celula_selecionada');
        await tapCell(tester, 12);
        await tester.tap(find.byKey(GameToolbar.pencilKey));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_06_jogo_modo_lapis');
        await tester.tap(find.byKey(GameScreen.pauseKey));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_07_pausa');
      });

      testWidgets('$tag conclusao', (tester) async {
        await Harness(saved: almostSolved(), settings: settings).pump(tester);
        await _openGame(tester);
        await tapCell(tester, 2);
        await tester.tap(find.byKey(NumberPad.keyFor(4)));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_08_conclusao');
      });

      testWidgets('$tag configuracoes', (tester) async {
        await Harness(settings: settings).pump(tester);
        await tester.tap(find.byKey(HomeScreen.settingsKey));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_09_configuracoes');
        await tester.tap(find.byKey(SettingsScreen.languageKey));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_10_escolha_idioma');
        await tester.tapAt(Offset.zero);
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView), const Offset(0, -600));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_23_configuracoes_fim');
        await tester.tap(find.byKey(SettingsScreen.licensesKey));
        await tester.pumpAndSettle();
        await _shot(tester, '${tag}_24_licencas');
      });
    }
  }

  testWidgets('pt falha na geracao', (tester) async {
    await Harness(
      settings: const Settings(language: AppLanguage.portugueseBrazil),
      generator: FakePuzzleGenerator(fail: true),
    ).pump(tester);
    await tester.tap(find.byKey(HomeScreen.levelKey(Difficulty.expert)));
    await tester.pumpAndSettle();
    await _shot(tester, 'pt_light_11_falha_na_geracao');
  });

  testWidgets('pt destaques ligados e desligados', (tester) async {
    for (final on in [true, false]) {
      await tester.pumpWidget(const SizedBox());
      await Harness(
        saved: _midGame(),
        settings: Settings(
          language: AppLanguage.portugueseBrazil,
          highlightSameNumbers: on,
          highlightUnits: on,
        ),
      ).pump(tester);
      await _openGame(tester);
      await tapCell(tester, 0);
      await tester.pumpAndSettle();
      await _shot(tester, 'pt_light_14_destaques_${on ? 'on' : 'off'}');
      // Casa vazia logo depois de um número: nenhum número destacado.
      await tapCell(tester, 40);
      await tester.pumpAndSettle();
      await _shot(tester, 'pt_light_15_vazia_${on ? 'on' : 'off'}');
    }
  });

  testWidgets('pt opções do jogo', (tester) async {
    const pt = Settings(language: AppLanguage.portugueseBrazil);
    Future<void> open(Settings settings, {Color? wallpaper}) async {
      await tester.pumpWidget(const SizedBox());
      await Harness(
        saved: _midGame(),
        settings: settings,
        wallpaperColor: wallpaper,
      ).pump(tester);
      await _openGame(tester);
    }

    await open(pt.copyWith(highlightErrors: false, highlightConflicts: true));
    await tapCell(tester, 40);
    await tester.pumpAndSettle();
    await _shot(tester, 'pt_light_16_repetidos');

    await open(pt.copyWith(numberFirst: true));
    await tester.tap(find.byKey(NumberPad.keyFor(4)));
    await tester.pumpAndSettle();
    await _shot(tester, 'pt_light_18_numero_primeiro');

    await open(pt);
    await tester.tap(find.byKey(GameToolbar.pencilKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(GameScreen.fillNotesKey));
    await tester.pumpAndSettle();
    await _shot(tester, 'pt_light_19_anotacoes_preenchidas');

    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await open(
        pt.copyWith(dynamicColors: true, theme: theme),
        wallpaper: const Color(0xFF2E7D32),
      );
      await tapCell(tester, 0);
      await tester.pumpAndSettle();
      await _shot(tester, 'pt_${theme.name}_20_papel_de_parede');
    }
  });

  // As três camadas da dica: uma técnica fácil e uma difícil.
  for (final lang in [AppLanguage.portugueseBrazil, AppLanguage.english]) {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      for (final (name, game) in [
        ('pointing', pointingGame()),
        ('xy_chain', xyChainGame()),
      ]) {
        final tag =
            '${lang == AppLanguage.english ? 'en' : 'pt'}_${theme.name}_17_'
            'dica_$name';
        testWidgets(tag, (tester) async {
          await Harness(
            saved: game,
            settings: Settings(language: lang, theme: theme),
          ).pump(tester);
          await _openGame(tester);
          await tester.tap(find.byKey(GameToolbar.hintKey));
          await tester.pumpAndSettle();
          await _shot(tester, '${tag}_1_onde');
          await tester.tap(find.byKey(HintPanel.nextKey));
          await tester.pumpAndSettle();
          await _shot(tester, '${tag}_2_por_que');
          await tester.tap(find.byKey(HintPanel.nextKey));
          await tester.pumpAndSettle();
          await _shot(tester, '${tag}_2b_passo_2');
          await tester.tap(find.byKey(HintPanel.showKey));
          await tester.pumpAndSettle();
          await _shot(tester, '${tag}_3_numero');
        });
      }
    }
  }

  testWidgets('pt dica com número errado', (tester) async {
    await Harness(
      saved: const PlaceNumber()(pointingGame(), 23, 8),
      settings: const Settings(
        language: AppLanguage.portugueseBrazil,
        highlightErrors: false,
      ),
    ).pump(tester);
    await _openGame(tester);
    await tester.tap(find.byKey(GameToolbar.hintKey));
    await tester.pumpAndSettle();
    await _shot(tester, 'pt_light_21_numero_errado');
    await tester.tap(find.byKey(HintPanel.nextKey));
    await tester.pumpAndSettle();
    await _shot(tester, 'pt_light_21_numero_errado_onde');
  });

  testWidgets('pt dica com fonte 2x', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await Harness(
      saved: xyChainGame(),
      settings: const Settings(language: AppLanguage.portugueseBrazil),
    ).pump(tester);
    await _openGame(tester);
    await tester.tap(find.byKey(GameToolbar.hintKey));
    await tester.pumpAndSettle();
    await _shot(tester, 'pt_light_22_dica_fonte_2x_1');
    await tester.tap(find.byKey(HintPanel.nextKey));
    await tester.pumpAndSettle();
    await _shot(tester, 'pt_light_22_dica_fonte_2x_2');
  });

  testWidgets('pt fonte 2x', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await Harness(
      saved: _midGame(),
      settings: const Settings(language: AppLanguage.portugueseBrazil),
    ).pump(tester);
    await _shot(tester, 'pt_light_12_inicio_fonte_2x');
    await _openGame(tester);
    await _shot(tester, 'pt_light_13_jogo_fonte_2x');
  });
}
