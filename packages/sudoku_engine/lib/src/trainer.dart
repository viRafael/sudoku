import 'dart:math';

import 'package:sudoku_engine/src/generator.dart';
import 'package:sudoku_engine/src/grid.dart';
import 'package:sudoku_engine/src/rater.dart';
import 'package:sudoku_engine/src/solver.dart';
import 'package:sudoku_engine/src/stable_random.dart';
import 'package:sudoku_engine/src/training_boards.dart';

/// Tabuleiros para treinar uma técnica: nenhum se resolve sem ela, e todos já
/// começam onde ela é o próximo passo.
///
/// Saem de uma lista pronta, com os números trocados e as linhas e colunas
/// embaralhadas: gerar um na hora levaria muitos segundos nas técnicas raras.
class Trainer {
  /// Cria um treinador sem estado.
  const new();

  /// Técnicas que dá para treinar. Ver o único lugar de um número é uma só,
  /// seja no bloco, na linha ou na coluna.
  static final List<Technique> techniques = List.unmodifiable([
    for (final t in Technique.values)
      if (t != Technique.hiddenSingleLine && t != Technique.contradiction) t,
  ]);

  /// [t] e as que são a mesma técnica em outro lugar.
  static Set<Technique> familyOf(Technique t) => switch (t) {
    Technique.hiddenSingleBox || Technique.hiddenSingleLine => const {
      Technique.hiddenSingleBox,
      Technique.hiddenSingleLine,
    },
    _ => {t},
  };

  /// O tabuleiro não se resolve sem [t], e ela é o próximo passo dele.
  static bool teaches(List<int> givens, Technique t) {
    const rater = Rater();
    final family = familyOf(t);
    final stuck = rater.fillWithout(givens, family);
    if (stuck == null) return false;
    for (var i = 0; i < cellCount; i++) {
      if (stuck[i] != givens[i]) return false;
    }
    return family.contains(rater.explain(givens)?.first.technique);
  }

  /// As pistas de um tabuleiro fixo de [t], para explicá-la.
  static List<int> exampleOf(Technique t) => _parse(trainingBoards[t]!.first);

  static List<int> _parse(String board) =>
      List.unmodifiable([for (final ch in board.split('')) int.parse(ch)]);

  /// Um tabuleiro de [t]. Lança [ArgumentError] se ela não se treina.
  Puzzle boardFor(Technique t, {Random? random}) {
    final boards = trainingBoards[t];
    if (boards == null) throw ArgumentError.value(t, 't', 'sem treino');
    final rng = random ?? Random();
    final base = _parse(boards[rng.nextInt(boards.length)]);
    // Embaralhar pode pôr outra eliminação na frente: aí sorteia de novo. A
    // versão original sempre serve.
    var givens = base;
    for (var i = 0; i < 20; i++) {
      final numbers = List<int>.generate(size, (n) => n + 1);
      stableShuffle(numbers, rng);
      final shuffled = [
        for (final v in Generator.shuffleGrid(base, rng))
          if (v == 0) 0 else numbers[v - 1],
      ];
      if (teaches(shuffled, t)) {
        givens = shuffled;
        break;
      }
    }
    return Puzzle(givens: givens, solution: const Solver().solve(givens)!);
  }
}
