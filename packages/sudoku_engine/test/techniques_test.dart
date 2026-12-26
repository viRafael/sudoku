import 'dart:math';

import 'package:sudoku_engine/src/grid.dart';
import 'package:sudoku_engine/sudoku_engine.dart';
import 'package:test/test.dart';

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

  // Prova por força bruta: pôr no puzzle um candidato eliminado não pode
  // deixar nenhuma solução. Quem conta é o Solver, que não usa técnicas.
  group('nenhuma eliminação tira o valor certo', () {
    const minUses = 100;
    for (final t in [Technique.wWing]) {
      test('${t.name}, em pelo menos $minUses usos', () {
        final profile = GenerationProfile(minClues: 22, maxClues: 26);
        var uses = 0;
        for (var seed = 0; uses < minUses && seed < 3000; seed++) {
          final p = const Generator().generate(profile, random: Random(seed));
          for (final step in _rater.trace(p.givens)) {
            if (step.technique != t) continue;
            uses++;
            expect(step.eliminated, isNotEmpty);
            for (final c in step.eliminated) {
              final reason = '$step\n${p.givens}';
              expect(p.solution[c.cell], isNot(c.value), reason: reason);
              final trial = List<int>.of(p.givens)..[c.cell] = c.value;
              expect(const Solver().countSolutions(trial), 0, reason: reason);
            }
          }
        }
        expect(uses, greaterThanOrEqualTo(minUses));
      }, timeout: const Timeout(Duration(minutes: 2)));
    }
  });
}
