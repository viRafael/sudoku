import 'dart:math';

import 'package:meta/meta.dart';
import 'package:sudoku_engine/src/grid.dart';
import 'package:sudoku_engine/src/rater.dart';
import 'package:sudoku_engine/src/solver.dart';

/// Técnicas que um puzzle pode ou deve exigir.
enum TechniqueRequirement {
  /// Resolve-se só com naked e hidden singles.
  singlesOnly,

  /// Qualquer puzzle de solução única serve.
  any,

  /// Não se resolve só com singles: exige técnicas mais avançadas.
  beyondSingles,
}

/// Perfil de geração: o que um puzzle precisa cumprir para ser aceito.
///
/// Os níveis do jogo são dados, não código: cada nível é só um perfil.
@immutable
final class GenerationProfile {
  /// Cria um perfil com a faixa de pistas iniciais, inclusiva nos dois
  /// extremos.
  const new({
    required this.minClues,
    required this.maxClues,
    this.techniques = TechniqueRequirement.any,
  }) : assert(minClues >= 17, 'nenhum Sudoku 9×9 único tem menos de 17'),
       assert(maxClues <= cellCount, 'no máximo 81 pistas'),
       assert(minClues <= maxClues, 'faixa invertida');

  /// Menor quantidade de pistas aceita.
  final int minClues;

  /// Maior quantidade de pistas aceita.
  final int maxClues;

  /// Técnicas exigidas para resolver o puzzle.
  final TechniqueRequirement techniques;

  @override
  bool operator ==(Object other) =>
      other is GenerationProfile &&
      other.minClues == minClues &&
      other.maxClues == maxClues &&
      other.techniques == techniques;

  @override
  int get hashCode => Object.hash(minClues, maxClues, techniques);

  @override
  String toString() =>
      'GenerationProfile($minClues–$maxClues, ${techniques.name})';
}

/// Um puzzle gerado: as pistas iniciais e a solução única.
@immutable
final class Puzzle {
  /// Cria um puzzle. As listas são copiadas e ficam imutáveis.
  new({required List<int> givens, required List<int> solution})
    : givens = List<int>.unmodifiable(givens),
      solution = List<int>.unmodifiable(solution) {
    checkShape(this.givens);
    checkShape(this.solution);
  }

  /// 81 valores; 0 nas células que o jogador preenche.
  final List<int> givens;

  /// 81 valores de 1 a 9.
  final List<int> solution;

  /// Quantidade de pistas iniciais.
  int get clueCount => givens.where((v) => v != 0).length;
}

/// Lançada quando o gerador esgota as tentativas sem cumprir o perfil.
final class GenerationException implements Exception {
  /// Cria a exceção para [profile] após [attempts] tentativas.
  const new(this.profile, this.attempts);

  /// Perfil que não foi atendido.
  final GenerationProfile profile;

  /// Tentativas feitas.
  final int attempts;

  @override
  String toString() =>
      'GenerationException: $profile não atendido em $attempts tentativas';
}

/// Gera puzzles com solução única.
///
/// Cria uma solução completa aleatória e remove pistas em ordem aleatória,
/// devolvendo cada pista cuja remoção deixaria mais de uma solução. Para
/// quando atinge a meta sorteada dentro da faixa do perfil ou quando nenhuma
/// pista pode mais sair. Se o resultado não cumprir o perfil, tenta de novo
/// com outra solução.
class Generator {
  /// Cria um gerador. [_solver] e [_rater] podem ser trocados nos testes.
  const new({this._solver = const Solver(), this._rater = const Rater()});

  final Solver _solver;
  final Rater _rater;

  /// Gera um puzzle que cumpre [profile].
  ///
  /// Com o mesmo [random] semeado, o resultado é sempre o mesmo. Lança
  /// [GenerationException] se nenhuma de [maxAttempts] tentativas servir.
  Puzzle generate(
    GenerationProfile profile, {
    Random? random,
    int maxAttempts = 100,
  }) {
    final rng = random ?? Random();
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final solution = _solver.solve(
        List<int>.filled(cellCount, 0),
        random: rng,
      )!;
      final target =
          profile.minClues +
          rng.nextInt(profile.maxClues - profile.minClues + 1);
      final givens = _dig(solution, target, rng);
      final clues = givens.where((v) => v != 0).length;
      if (clues < profile.minClues || clues > profile.maxClues) continue;
      if (!_meetsTechniques(profile.techniques, givens)) continue;
      return Puzzle(givens: givens, solution: solution);
    }
    throw GenerationException(profile, maxAttempts);
  }

  bool _meetsTechniques(TechniqueRequirement req, List<int> givens) =>
      switch (req) {
        TechniqueRequirement.any => true,
        TechniqueRequirement.singlesOnly => _rater.solvableWithSingles(givens),
        TechniqueRequirement.beyondSingles => !_rater.solvableWithSingles(
          givens,
        ),
      };

  List<int> _dig(List<int> solution, int target, Random rng) {
    final givens = List<int>.of(solution);
    final order = List<int>.generate(cellCount, (i) => i)..shuffle(rng);
    var clues = cellCount;
    for (final i in order) {
      if (clues <= target) break;
      final value = givens[i];
      givens[i] = 0;
      if (_solver.hasUniqueSolution(givens)) {
        clues--;
      } else {
        givens[i] = value;
      }
    }
    return givens;
  }
}
