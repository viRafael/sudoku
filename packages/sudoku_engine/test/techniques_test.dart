import 'dart:math';

import 'package:sudoku_engine/src/grid.dart';
import 'package:sudoku_engine/sudoku_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

const _rater = Rater();

/// Aplica [t] a um tabuleiro vazio em que toda célula aceita tudo, menos as de
/// [only] (candidatos exatos) e as de [without] (sem o número dado).
LogicStep? _try(
  Technique t, {
  required Map<int, List<int>> only,
  Map<int, List<int>> without = const {},
}) {
  final cand = List<int>.filled(cellCount, allCandidates);
  only.forEach((i, values) {
    cand[i] = values.fold(0, (m, v) => m | bitOf(v));
  });
  without.forEach((v, cells) {
    for (final i in cells) {
      cand[i] &= ~bitOf(v);
    }
  });
  return _rater.tryTechnique(List<int>.filled(cellCount, 0), cand, t);
}

/// Índice da célula na linha [r] e coluna [c], de 1 a 9.
int _at(int r, int c) => (r - 1) * 9 + c - 1;

Matcher _removes(int value, List<int> cells) =>
    unorderedEquals([for (final i in cells) (cell: i, value: value)]);

void main() {
  group('W-Wing', () {
    final a = _at(1, 1);
    final b = _at(2, 5);
    final pair = {
      a: [1, 2],
      b: [1, 2],
    };
    // Na linha 9, o 1 só cabe nas colunas 1 e 5.
    final row9 = [
      for (var c = 1; c <= 9; c++)
        if (c != 1 && c != 5) _at(9, c),
    ];

    test('tira o outro número de quem vê as duas células', () {
      final step = _try(Technique.wWing, only: pair, without: {1: row9})!;
      expect(
        step.eliminated,
        _removes(2, [
          for (final c in [4, 5, 6]) _at(1, c),
          for (final c in [1, 2, 3]) _at(2, c),
        ]),
      );
      expect(step.pattern, [a, _at(9, 1), _at(9, 5), b]);
      expect(step.units, [8]);
      expect(step.placement, isNull);
    });

    test('sem o par conjugado, não vale', () {
      final loose = row9.sublist(1);
      expect(_try(Technique.wWing, only: pair, without: {1: loose}), isNull);
    });

    test('células com candidatos diferentes não valem', () {
      final other = {
        a: [1, 2],
        b: [1, 3],
      };
      expect(_try(Technique.wWing, only: other, without: {1: row9}), isNull);
    });

    test('a ligação precisa ver as duas pontas', () {
      // O 1 da linha 9 fica nas colunas 1 e 6: a 6 não vê a célula b.
      final wrong = [
        for (var c = 1; c <= 9; c++)
          if (c != 1 && c != 6) _at(9, c),
      ];
      expect(_try(Technique.wWing, only: pair, without: {1: wrong}), isNull);
    });
  });

  group('Unique Rectangle', () {
    Map<int, List<int>> corners(int r2, int c2, List<int> last) => {
      _at(1, 1): [1, 2],
      _at(1, c2): [1, 2],
      _at(r2, 1): [1, 2],
      _at(r2, c2): last,
    };

    test('a quarta célula perde os dois números', () {
      final step = _try(
        Technique.uniqueRectangle,
        only: corners(2, 4, [1, 2, 5]),
      )!;
      final target = _at(2, 4);
      expect(step.eliminated, [
        (cell: target, value: 1),
        (cell: target, value: 2),
      ]);
      expect(step.pattern, [_at(1, 1), _at(1, 4), target, _at(2, 1)]);
      expect(step.units, [0, 1, 9, 12]);
    });

    test('também com as colunas na mesma pilha', () {
      final step = _try(
        Technique.uniqueRectangle,
        only: corners(4, 2, [1, 2, 5, 6]),
      )!;
      expect(step.eliminated.map((c) => c.cell).toSet(), {_at(4, 2)});
    });

    test('em quatro blocos ou num só, trocar os números não vale', () {
      for (final (r, c) in [(4, 4), (2, 2)]) {
        final only = corners(r, c, [1, 2, 5]);
        expect(_try(Technique.uniqueRectangle, only: only), isNull);
      }
    });

    test('a quarta célula precisa ter os dois números e mais algum', () {
      for (final last in [
        [1, 5],
        [1, 2],
      ]) {
        final only = corners(2, 4, last);
        expect(_try(Technique.uniqueRectangle, only: only), isNull);
      }
    });

    test('uma das três células com um candidato a mais não vale', () {
      final only = corners(2, 4, [1, 2, 5])..[_at(1, 4)] = [1, 2, 7];
      expect(_try(Technique.uniqueRectangle, only: only), isNull);
    });
  });

  group('XY-Chain', () {
    final chain = {
      _at(1, 1): [1, 2],
      _at(1, 5): [2, 3],
      _at(5, 5): [3, 4],
      _at(5, 9): [1, 4],
    };

    test('o número das pontas sai de quem vê as duas', () {
      final step = _try(Technique.xyChain, only: chain)!;
      expect(step.eliminated, _removes(1, [_at(1, 9), _at(5, 1)]));
      expect(step.pattern, chain.keys, reason: 'na ordem da cadeia');
      expect(step.used, hasLength(8));
    });

    test('um elo quebrado não vale', () {
      final broken = {...chain}..[_at(5, 5)] = [3, 5];
      expect(_try(Technique.xyChain, only: broken), isNull);
    });

    test('pontas com números diferentes não valem', () {
      final open = {...chain}..[_at(5, 9)] = [4, 6];
      expect(_try(Technique.xyChain, only: open), isNull);
    });

    test('uma célula com três candidatos não entra na cadeia', () {
      final wide = {...chain}..[_at(1, 5)] = [2, 3, 7];
      expect(_try(Technique.xyChain, only: wide), isNull);
    });
  });

  // Prova por força bruta: pôr no tabuleiro um candidato eliminado não pode
  // deixar nenhuma solução. Quem conta é o Solver, que não usa técnicas. A
  // técnica é procurada em cada posição da partida, mesmo que haja outra mais
  // simples, e vale um uso por puzzle.
  group('nenhuma eliminação tira o valor certo', () {
    const minUses = 100;
    for (final t in [
      Technique.wWing,
      Technique.uniqueRectangle,
      Technique.xyChain,
    ]) {
      test('${t.name}, em $minUses puzzles', () {
        final profile = GenerationProfile(minClues: 22, maxClues: 26);
        var uses = 0;
        for (var seed = 0; uses < minUses && seed < 3000; seed++) {
          final rng = Random(seed);
          final p = const Generator().generate(profile, random: rng);
          final cells = List<int>.of(p.givens);
          final empty = [
            for (var i = 0; i < cellCount; i++)
              if (cells[i] == 0) i,
          ]..shuffle(rng);
          for (final next in empty) {
            final step = _rater.tryTechnique(cells, candidatesOf(cells), t);
            if (step == null) {
              cells[next] = p.solution[next];
              continue;
            }
            uses++;
            for (final c in step.eliminated) {
              final reason = '$step\n$cells';
              expect(p.solution[c.cell], isNot(c.value), reason: reason);
              final trial = List<int>.of(cells)..[c.cell] = c.value;
              expect(const Solver().countSolutions(trial), 0, reason: reason);
            }
            break;
          }
        }
        expect(uses, greaterThanOrEqualTo(minUses));
      }, timeout: const Timeout(Duration(minutes: 2)));
    }
  });
}
