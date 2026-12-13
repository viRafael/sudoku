import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/difficulty.dart';

/// Estado completo de uma partida.
///
/// Imutável: cada ação produz uma sessão nova. Desfazer e refazer usam pilhas
/// de tabuleiros (snapshots). O contador de erros não volta com o desfazer:
/// erros já contabilizados continuam contando.
@immutable
final class GameSession {
  new({
    required this.difficulty,
    required this.board,
    required List<int> solution,
    this.elapsed = Duration.zero,
    this.isPaused = false,
    this.mistakes = 0,
    List<Board> undoStack = const [],
    List<Board> redoStack = const [],
  }) : solution = List<int>.unmodifiable(solution),
       undoStack = List<Board>.unmodifiable(undoStack),
       redoStack = List<Board>.unmodifiable(redoStack) {
    if (this.solution.length != Board.cellCount) {
      throw ArgumentError.value(solution.length, 'solution', 'precisa ter 81');
    }
  }

  /// Partida nova a partir das pistas e da solução.
  factory start({
    required Difficulty difficulty,
    required List<int> givens,
    required List<int> solution,
  }) => GameSession(
    difficulty: difficulty,
    board: Board.fromGivens(givens),
    solution: solution,
  );

  final Difficulty difficulty;
  final Board board;

  /// Solução única do puzzle (81 valores de 1 a 9).
  final List<int> solution;

  /// Tempo de jogo acumulado até a última pausa ou salvamento. O tempo em
  /// curso é medido fora do domínio (Stopwatch) e somado ao pausar.
  final Duration elapsed;
  final bool isPaused;

  /// Números errados inseridos. Apenas informativo (RF14).
  final int mistakes;
  final List<Board> undoStack;
  final List<Board> redoStack;

  bool get canUndo => undoStack.isNotEmpty;

  bool get canRedo => redoStack.isNotEmpty;

  /// Tabuleiro completo e igual à solução. Como a solução é única, isso
  /// equivale a cada linha, coluna e bloco ter 1 a 9 sem repetição.
  bool get isCompleted {
    for (var i = 0; i < Board.cellCount; i++) {
      if (board[i].value != solution[i]) return false;
    }
    return true;
  }

  /// Indica se a célula tem um número diferente da solução.
  bool isMistakeAt(int index) {
    final cell = board[index];
    return !cell.isEmpty && cell.value != solution[index];
  }

  /// Quantas células têm [n] corretamente colocado.
  int correctCount(int n) {
    var count = 0;
    for (var i = 0; i < Board.cellCount; i++) {
      if (board[i].value == n && solution[i] == n) count++;
    }
    return count;
  }

  /// Os nove [n] estão corretamente colocados (RF07b).
  bool isNumberComplete(int n) => correctCount(n) == 9;

  /// Aplica um novo tabuleiro como jogada: o atual vai para a pilha de
  /// desfazer e a pilha de refazer é descartada.
  GameSession applyMove(Board next, {int mistakesAdded = 0}) => copyWith(
    board: next,
    undoStack: [...undoStack, board],
    redoStack: const [],
    mistakes: mistakes + mistakesAdded,
  );

  GameSession copyWith({
    Board? board,
    Duration? elapsed,
    bool? isPaused,
    int? mistakes,
    List<Board>? undoStack,
    List<Board>? redoStack,
  }) => GameSession(
    difficulty: difficulty,
    board: board ?? this.board,
    solution: solution,
    elapsed: elapsed ?? this.elapsed,
    isPaused: isPaused ?? this.isPaused,
    mistakes: mistakes ?? this.mistakes,
    undoStack: undoStack ?? this.undoStack,
    redoStack: redoStack ?? this.redoStack,
  );

  @override
  bool operator ==(Object other) =>
      other is GameSession &&
      other.difficulty == difficulty &&
      other.board == board &&
      _listEquals(other.solution, solution) &&
      other.elapsed == elapsed &&
      other.isPaused == isPaused &&
      other.mistakes == mistakes &&
      _listEquals(other.undoStack, undoStack) &&
      _listEquals(other.redoStack, redoStack);

  @override
  int get hashCode => Object.hash(
    difficulty,
    board,
    Object.hashAll(solution),
    elapsed,
    isPaused,
    mistakes,
    undoStack.length,
    redoStack.length,
  );

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
