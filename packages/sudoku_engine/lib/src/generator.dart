import 'dart:math';

import 'package:meta/meta.dart';
import 'package:sudoku_engine/src/rater.dart';
import 'package:sudoku_engine/src/solver.dart';
import 'package:sudoku_engine/src/stable_random.dart';
import 'package:sudoku_engine/src/variant.dart';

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
    this.variant = Variant.classic,
  }) {
    if (minClues < variant.minClues) {
      throw ArgumentError.value(
        minClues,
        'minClues',
        'menor que ${variant.minClues}',
      );
    }
    if (maxClues > variant.cellCount || minClues > maxClues) {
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

  /// Regras do tabuleiro.
  final Variant variant;

  /// A nota está na faixa e há passos trabalhosos o bastante.
  bool accepts(Rating rating) =>
      acceptsScore(rating.score) && rating.stepsFrom(stepsFrom) >= minSteps;

  /// [score] está na faixa do perfil.
  bool acceptsScore(double score) => score >= minScore && score <= maxScore;

  @override
  bool operator ==(Object other) =>
      other is GenerationProfile &&
      other.variant == variant &&
      other.minClues == minClues &&
      other.maxClues == maxClues &&
      other.minScore == minScore &&
      other.maxScore == maxScore &&
      other.minSteps == minSteps &&
      other.stepsFrom == stepsFrom;

  @override
  int get hashCode => Object.hash(
    minClues,
    maxClues,
    minScore,
    maxScore,
    minSteps,
    stepsFrom,
    variant,
  );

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
  /// Lança [ArgumentError] se as listas não servirem para [variant], se
  /// a solução tiver vazios ou se alguma pista diferir da solução.
  new({
    required List<int> givens,
    required List<int> solution,
    this.rating,
    this.variant = Variant.classic,
  }) : givens = List<int>.unmodifiable(givens),
       solution = List<int>.unmodifiable(solution) {
    variant.layout
      ..checkShape(this.givens)
      ..checkShape(this.solution);
    for (var i = 0; i < variant.cellCount; i++) {
      final g = this.givens[i];
      if (this.solution[i] == 0 || (g != 0 && g != this.solution[i])) {
        throw ArgumentError('pistas e solução não batem na célula $i');
      }
    }
  }

  /// Um valor por célula; 0 nas células que o jogador preenche.
  final List<int> givens;

  /// O tabuleiro completo.
  final List<int> solution;

  /// Regras do tabuleiro.
  final Variant variant;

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

  /// Só para o clássico; as outras regras usam os próprios.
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
    final variant = profile.variant;
    final classic = variant == Variant.classic;
    final solver = classic ? _solver : Solver(variant: variant);
    final rater = classic ? _rater : Rater(variant: variant);
    final cellCount = variant.cellCount;
    final solution = shuffleGrid(
      solver.solve(List<int>.filled(cellCount, 0), random: rng)!,
      rng,
      variant: variant,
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
      if (!solver.hasUniqueSolution(givens)) {
        givens[i] = value;
        continue;
      }
      clues--;
      if (clues > target) continue;
      if (needsMoreThanSingles && rater.solvableWithSingles(givens)) {
        continue; // fácil demais: continua cavando
      }
      final rating = rater.rate(givens);
      if (profile.accepts(rating)) {
        return Puzzle(
          givens: givens,
          solution: solution,
          rating: rating,
          variant: variant,
        );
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
  static List<int> shuffleGrid(
    List<int> grid,
    Random rng, {
    Variant variant = Variant.classic,
  }) {
    final Variant(:size, :boxRows, :boxCols) = variant;
    if (variant.diagonals) return _turn(grid, size, rng);
    List<int> shuffled(int n) {
      final list = List<int>.generate(n, (i) => i);
      stableShuffle(list, rng);
      return list;
    }

    // Grupos de [k] linhas (ou colunas) que cruzam os mesmos blocos.
    List<int> order(int k) => [
      for (final g in shuffled(size ~/ k))
        for (final j in shuffled(k)) g * k + j,
    ];

    final rows = order(boxRows);
    final cols = order(boxCols);
    // Só com blocos quadrados a transposta continua válida.
    final transpose = boxRows == boxCols && rng.nextBool();
    final out = List<int>.filled(grid.length, 0);
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        out[r * size + c] = transpose
            ? grid[rows[c] * size + cols[r]]
            : grid[rows[r] * size + cols[c]];
      }
    }
    return out;
  }

  /// [grid] com os números trocados entre si e as posições de [shuffleGrid]:
  /// outro tabuleiro para quem joga, com o mesmo raciocínio.
  static List<int> disguise(
    List<int> grid,
    Random rng, {
    Variant variant = Variant.classic,
  }) {
    final numbers = List<int>.generate(variant.size, (n) => n + 1);
    stableShuffle(numbers, rng);
    return [
      for (final v in shuffleGrid(grid, rng, variant: variant))
        if (v == 0) 0 else numbers[v - 1],
    ];
  }

  /// Uma das oito rotações e reflexões, que mantêm as diagonais no lugar.
  static List<int> _turn(List<int> grid, int size, Random rng) {
    final flipRows = rng.nextBool();
    final flipCols = rng.nextBool();
    final transpose = rng.nextBool();
    final last = size - 1;
    final out = List<int>.filled(grid.length, 0);
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        final a = flipRows ? last - r : r;
        final b = flipCols ? last - c : c;
        out[r * size + c] = grid[transpose ? b * size + a : a * size + b];
      }
    }
    return out;
  }
}
