import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/codecs/game_session_codec.dart';
import 'package:sudoku/data/services/engine_technique_finder.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/usecases/find_hint.dart';
import 'package:sudoku/domain/usecases/request_hint.dart';
import 'package:sudoku_engine/sudoku_engine.dart';

import '../support/fakes.dart';

void main() {
  test('toda técnica do motor tem uma no domínio', () {
    for (final t in Technique.values) {
      expect(EngineTechniqueFinder.techniqueFor(t).name, t.name);
    }
  });

  test('aponta uma célula vazia; tabuleiro completo não tem passo', () {
    final hint = const EngineTechniqueFinder().explain(puzzleGivens)!;
    expect(puzzleGivens[hint.cell], 0);
    expect(hint.steps.last.placement!.value, puzzleSolution[hint.cell]);
    expect(const EngineTechniqueFinder().explain(puzzleSolution), isNull);
  });

  test('Especialista salvo antes das faixas novas: a dica vai até o fim', () {
    // Até a versão 1.0.1, o nível aceitava puzzles que exigem contradição.
    final old = GenerationProfile(
      minClues: 22,
      maxClues: 27,
      minScore: Technique.contradiction.score,
      maxScore: Technique.contradiction.score,
    );
    final p = const Generator().generate(old, random: Random(1));
    final saved = jsonEncode(
      GameSessionCodec.encode(
        GameSession.start(
          difficulty: Difficulty.expert,
          givens: p.givens,
          solution: p.solution,
        ),
      ),
    );
    var session = GameSessionCodec.decode(jsonDecode(saved));
    expect(p.rating!.hardest, Technique.contradiction);
    var needsHypothesis = false;
    while (!session.isCompleted) {
      final hint =
          const FindHint(EngineTechniqueFinder())(session)! as LogicHint;
      needsHypothesis |= hint.steps.any(
        (s) => s.technique == HintTechnique.contradiction,
      );
      session = const RequestHint()(session, selected: hint.cell).session;
    }
    expect(needsHypothesis, isTrue);
  });
}
