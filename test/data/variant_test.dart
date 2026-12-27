import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/codecs/game_session_codec.dart';
import 'package:sudoku/data/repositories/file_mode_repository.dart';
import 'package:sudoku/data/services/engine_mode_puzzles.dart';
import 'package:sudoku/data/services/engine_technique_finder.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/domain/usecases/complete_game.dart';
import 'package:sudoku/domain/usecases/fill_notes.dart';
import 'package:sudoku/domain/usecases/find_hint.dart';
import 'package:sudoku/domain/usecases/place_number.dart';
import 'package:sudoku/domain/usecases/request_hint.dart';
import 'package:sudoku/l10n/generated/app_localizations_en.dart';
import 'package:sudoku/l10n/generated/app_localizations_pt.dart';
import 'package:sudoku/presentation/hint_text.dart';
import 'package:sudoku_engine/sudoku_engine.dart' as engine;

import '../support/fakes.dart';

GameSession _start(Variant v, Difficulty level, int seed) {
  final puzzle = EngineVariantGenerator.boardFor(v, level, seed);
  return GameSession.start(
    difficulty: level,
    givens: puzzle.givens,
    solution: puzzle.solution,
    variant: v,
  );
}

const _find = FindHint(EngineTechniqueFinder());

void main() {
  test('a geometria do app é a do motor', () {
    for (final v in Variant.values) {
      final layout = EngineTechniqueFinder.engineVariant(v).layout;
      expect(v.units, layout.units);
      for (var i = 0; i < v.cellCount; i++) {
        expect(v.peersOf(i), layout.peers[i]);
      }
    }
  });

  for (final mode in [GameMode.mini, GameMode.diagonal]) {
    for (final level in mode.levels) {
      final v = mode.variant;
      test('${v.name} ${level.name}: as dicas levam ao fim', () {
        final (pt, en) = (AppLocalizationsPt(), AppLocalizationsEn());
        for (var seed = 0; seed < 8; seed++) {
          var s = _start(v, level, seed);
          expect(s.invariantViolation(), isNull);
          while (!s.isCompleted) {
            final hint = _find(s)! as LogicHint;
            for (final (k, step) in hint.steps.indexed) {
              expect(step.technique, isNot(HintTechnique.contradiction));
              final candidates = hint.candidatesAt(k, s.board);
              for (final l in [pt, en]) {
                expect(hintLookText(l, step, v), isNotEmpty);
                final why = hintWhyText(
                  l,
                  step,
                  candidates,
                  isFirst: k == 0,
                  variant: v,
                );
                expect(why, isNotEmpty);
                if (v == Variant.mini) expect(why, isNot(contains('iagonal')));
              }
            }
            final (:cell, :value) = hint.steps.last.placement!;
            expect(value, s.solution[cell]);
            s = const PlaceNumber()(s, cell, value);
          }
          expect(s.mistakes, 0);
        }
      });
    }
  }

  test('a dica cita a diagonal pelo nome', () {
    const step = HintStep(
      technique: HintTechnique.hiddenSingleLine,
      units: [27],
      pattern: [40],
      used: [(cell: 40, value: 5)],
      eliminated: [],
      placement: (cell: 40, value: 5),
    );
    final l = AppLocalizationsPt();
    expect(
      hintLookText(l, step, Variant.diagonal),
      startsWith('Olhe a diagonal que desce para a direita.'),
    );
    expect(
      hintWhyText(l, step, const {}, isFirst: true, variant: Variant.diagonal),
      allOf(
        contains('O 5 da diagonal que desce para a direita'),
        contains('linha, coluna, bloco ou diagonal'),
      ),
    );
  });

  test('anotar tudo e a dica direta seguem a regra do tabuleiro', () {
    for (final (v, level) in [
      (Variant.mini, Difficulty.easy),
      (Variant.diagonal, Difficulty.hard),
    ]) {
      final s = _start(v, level, 3);
      final noted = const FillNotes()(s);
      for (var i = 0; i < v.cellCount; i++) {
        if (s.board[i].isEmpty) {
          expect(noted.board[i].noteList, contains(s.solution[i]));
          expect(noted.board[i].noteList.last, lessThanOrEqualTo(v.size));
        }
      }
      final result = const RequestHint()(noted);
      expect(result.session.board[result.index!].value, isNot(0));
      expect(result.session.mistakes, 0);
    }
  });

  test('partida e estatísticas de cada modo em arquivo próprio', () async {
    final dir = await Directory.systemTemp.createTemp('modes');
    addTearDown(() => dir.delete(recursive: true));
    final modes = FileModeRepository(dir);
    for (final mode in [GameMode.mini, GameMode.diagonal]) {
      var s = const FillNotes()(_start(mode.variant, Difficulty.medium, 1));
      await modes.gameOf(mode).save(s);
      expect(
        (await FileModeRepository(dir).gameOf(mode).load()).valueOrNull,
        s,
      );
      for (var i = 0; i < s.solution.length; i++) {
        s = const PlaceNumber()(s, i, s.solution[i]);
      }
      final done = CompleteGame(modes.gameOf(mode), modes.statsOf(mode))(
        s,
        const Duration(minutes: 2),
      )!;
      await done.cleared;
      final stats = (await FileModeRepository(
        dir,
      ).statsOf(mode)!.load()).valueOrNull!;
      expect(stats[Difficulty.medium].completed, 1);
    }
    expect(modes.statsOf(GameMode.training), isNull);
    expect(
      {for (final f in dir.listSync(recursive: true).whereType<File>()) f.path},
      {
        '${dir.path}/modes/mini-stats.json',
        '${dir.path}/modes/diagonal-stats.json',
      },
    );
  });

  test('o clássico é gravado sem o campo novo, e um 7 no mini é recusado', () {
    expect(
      GameSessionCodec.encode(newSession()).keys,
      isNot(contains('variant')),
    );
    final s = _start(Variant.mini, Difficulty.easy, 1);
    final json = jsonDecode(
      jsonEncode(GameSessionCodec.encode(s)),
    ) as Map<String, Object?>;
    expect(GameSessionCodec.decode(json), s);
    final board = json['board']! as Map<String, Object?>;
    final empty = (board['v']! as String).indexOf('.');
    board['v'] = (board['v']! as String).replaceRange(empty, empty + 1, '7');
    expect(
      () => GameSessionCodec.decode(json),
      throwsA(isA<SaveFormatException>()),
    );
  });

  test('os nomes das variantes são os do motor', () {
    expect(
      [for (final v in Variant.values) v.name],
      [for (final v in engine.Variant.values) v.name],
    );
  });
}
