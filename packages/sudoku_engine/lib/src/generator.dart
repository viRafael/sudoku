import 'dart:math';

import 'package:meta/meta.dart';
import 'package:sudoku_engine/src/grid.dart';
import 'package:sudoku_engine/src/rater.dart';
import 'package:sudoku_engine/src/solver.dart';
import 'package:sudoku_engine/src/stable_random.dart';

/// Perfil de geração: o que um puzzle precisa cumprir para ser aceito.
///
/// Os níveis do jogo são dados, não código: cada nível é só um perfil, com
/// uma faixa de pistas, uma faixa de nota ([Rating.score]) e um mínimo de
/// passos trabalhosos, para um só passo difícil não definir o nível.
@immutable
final class GenerationProfile {
  /// Cria um perfil. As faixas são inclusivas nos dois extremos.
  ///
  /// Lança [ArgumentError] (também no build de release) se as faixas forem
  /// impossíveis.
  new({
    required this.minClues,
    required this.maxClues,
    this.minScore = 0,
    this.maxScore = Rating.unsolvedScore,
    this.minSteps = 0,
    this.stepsFrom = 0,
  }) {
    if (minClues < 17) {
      throw ArgumentError.value(minClues, 'minClues', 'menor que 17');
    }
    if (maxClues > cellCount || minClues > maxClues) {
      throw ArgumentError('faixa de pistas inválida: $minClues–$maxClues');
    }
    if (minScore < 0 || minScore > maxScore) {
      throw ArgumentError('faixa de nota inválida: $minScore–$maxScore');
    }
    if (minSteps < 0) {
      throw ArgumentError.value(minSteps, 'minSteps', 'negativo');
    }
  }

  /// Menor quantidade de pistas aceita.
  final int minClues;

  /// Maior quantidade de pistas aceita.
  final int maxClues;

  /// Menor nota aceita.
  final double minScore;

  /// Maior nota aceita.
  final double maxScore;

  /// Mínimo de passos com técnicas de nota [stepsFrom] ou maior.
  final int minSteps;

  /// Nota a partir da qual um passo conta para [minSteps].
  final double stepsFrom;

  /// A nota está na faixa e há passos trabalhosos o bastante.
  bool accepts(Rating rating) =>
      acceptsScore(rating.score) && rating.stepsFrom(stepsFrom) >= minSteps;

  /// [score] está na faixa do perfil.
  bool acceptsScore(double score) => score >= minScore && score <= maxScore;

  @override
  bool operator ==(Object other) =>
      other is GenerationProfile &&
      other.minClues == minClues &&
      other.maxClues == maxClues &&
      other.minScore == minScore &&
      other.maxScore == maxScore &&
      other.minSteps == minSteps &&
      other.stepsFrom == stepsFrom;

  @override
  int get hashCode =>
      Object.hash(minClues, maxClues, minScore, maxScore, minSteps, stepsFrom);

  @override
  String toString() =>
      'GenerationProfile(pistas $minClues–$maxClues, nota $minScore–$maxScore, '
      '$minSteps passos de $stepsFrom ou mais)';
}

/// Um puzzle gerado: as pistas iniciais, a solução única e a avaliação.
@immutable
final class Puzzle {
  /// Cria um puzzle. As listas são copiadas e ficam imutáveis.
  ///
  /// Lança [ArgumentError] se as listas não tiverem 81 valores de 0 a 9, se
  /// a solução tiver vazios ou se alguma pista diferir da solução.
  new({required List<int> givens, required List<int> solution, this.rating})
    : givens = List<int>.unmodifiable(givens),
      solution = List<int>.unmodifiable(solution) {
    checkShape(this.givens);
    checkShape(this.solution);
    for (var i = 0; i < cellCount; i++) {
      final g = this.givens[i];
      if (this.solution[i] == 0 || (g != 0 && g != this.solution[i])) {
        throw ArgumentError('pistas e solução não batem na célula $i');
      }
    }
  }

  /// 81 valores; 0 nas células que o jogador preenche.
  final List<int> givens;

  /// 81 valores de 1 a 9.
  final List<int> solution;

  /// Avaliação feita na geração, se houver.
  final Rating? rating;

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

/// Gera puzzles com solução única e dificuldade controlada.
///
/// Cada tentativa:
/// 1. cria uma solução completa aleatória e embaralha bandas, pilhas, linhas,
///    colunas e a transposição, para não favorecer nenhuma região da grade;
/// 2. remove pistas em ordem aleatória, devolvendo as que deixariam mais de
///    uma solução, até a meta de pistas sorteada na faixa do perfil;
/// 3. a partir da meta ("cavada guiada"), avalia o puzzle a cada pista
///    removida: aceita se cumprir o perfil; continua cavando se estiver fácil
///    demais (até o mínimo de pistas); desiste da tentativa se passar.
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
    int maxAttempts = 200,
  }) {
    if (maxAttempts < 1) {
      throw ArgumentError.value(maxAttempts, 'maxAttempts', 'menor que 1');
    }
    final rng = random ?? Random();
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final puzzle = _attempt(profile, rng);
      if (puzzle != null) return puzzle;
    }
    throw GenerationException(profile, maxAttempts);
  }

  Puzzle? _attempt(GenerationProfile profile, Random rng) {
    final solution = shuffleGrid(
      _solver.solve(List<int>.filled(cellCount, 0), random: rng)!,
      rng,
    );
    final target =
        profile.minClues + rng.nextInt(profile.maxClues - profile.minClues + 1);
    // Abaixo de "só singles" não precisa da avaliação completa.
    final needsMoreThanSingles = profile.minScore > Technique.nakedSingle.score;

    final givens = List<int>.of(solution);
    final order = List<int>.generate(cellCount, (i) => i);
    stableShuffle(order, rng);
    var clues = cellCount;
    for (final i in order) {
      if (clues <= profile.minClues) break;
      final value = givens[i];
      givens[i] = 0;
      if (!_solver.hasUniqueSolution(givens)) {
        givens[i] = value;
        continue;
      }
      clues--;
      if (clues > target) continue;
      if (needsMoreThanSingles && _rater.solvableWithSingles(givens)) {
        continue; // fácil demais: continua cavando
      }
      final rating = _rater.rate(givens);
      if (profile.accepts(rating)) {
        return Puzzle(givens: givens, solution: solution, rating: rating);
      }
      if (rating.score > profile.maxScore) return null; // difícil demais
    }
    return null;
  }

  /// Aplica a [grid] uma transformação aleatória que preserva a validade:
  /// permuta bandas, pilhas, linhas dentro de cada banda, colunas dentro de
  /// cada pilha e, com chance de 1/2, transpõe.
  ///
  /// O solver preenche a grade vazia sempre a partir do canto superior
  /// esquerdo, o que dá um viés de posição medido em 100 mil grades (MG-04).
  @visibleForTesting
  static List<int> shuffleGrid(List<int> grid, Random rng) {
    List<int> three() {
      final list = [0, 1, 2];
      stableShuffle(list, rng);
      return list;
    }

    List<int> order() => [
      for (final g in three())
        for (final k in three()) g * 3 + k,
    ];

    final rows = order();
    final cols = order();
    final transpose = rng.nextBool();
    final out = List<int>.filled(cellCount, 0);
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        out[r * size + c] = transpose
            ? grid[rows[c] * size + cols[r]]
            : grid[rows[r] * size + cols[c]];
      }
    }
    return out;
  }
}
