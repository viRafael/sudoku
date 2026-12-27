/// Confere um tabuleiro que veio de fora.
abstract interface class PuzzleChecker {
  /// A solução de [givens], ou `null` se ela não existir, não for única ou for
  /// difícil demais de conferir. Nunca demora: o trabalho tem limite.
  Future<List<int>?> solve(List<int> givens);
}
