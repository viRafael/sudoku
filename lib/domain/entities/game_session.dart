import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/board_delta.dart';
import 'package:sudoku/domain/entities/cell.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/hint.dart';

/// Estado completo de uma partida.
///
/// Imutável: cada ação produz uma sessão nova. Desfazer e refazer usam pilhas
/// de diferenças ([BoardDelta]): só as células que cada jogada mudou. O
/// contador de erros não volta com o desfazer: erros já contabilizados
/// continuam contando.
@immutable
final class GameSession {
  new({
    required this.difficulty,
    required this.board,
    required List<int> solution,
    this.technique,
    this.elapsed = Duration.zero,
    this.isPaused = false,
    this.mistakes = 0,
    this.hintsUsed = 0,
    Set<int> hintedCells = const {},
    List<BoardDelta> undoStack = const [],
    List<BoardDelta> redoStack = const [],
  }) : solution = List<int>.unmodifiable(solution),
       hintedCells = Set<int>.unmodifiable(hintedCells),
       undoStack = List<BoardDelta>.unmodifiable(undoStack),
       redoStack = List<BoardDelta>.unmodifiable(redoStack) {
    if (this.solution.length != Board.cellCount) {
      throw ArgumentError.value(solution.length, 'solution', 'precisa ter 81');
    }
  }

  /// Partida nova a partir das pistas e da solução.
  factory start({
    required Difficulty difficulty,
    required List<int> givens,
    required List<int> solution,
    HintTechnique? technique,
  }) => GameSession(
    difficulty: difficulty,
    board: Board.fromGivens(givens),
    solution: solution,
    technique: technique,
  );

  /// No treino, não diz nada: quem define a partida é a [technique].
  final Difficulty difficulty;

  /// A técnica treinada, ou `null` fora do treino.
  final HintTechnique? technique;
  final Board board;

  /// Solução única do puzzle (81 valores de 1 a 9).
  final List<int> solution;

  /// Tempo de jogo acumulado até a última pausa ou salvamento. O tempo em
  /// curso é medido fora do domínio (`Clock`) e somado ao pausar.
  final Duration elapsed;
  final bool isPaused;

  /// Números errados inseridos. Apenas informativo (RF14).
  final int mistakes;

  /// Dicas usadas, inclusive as desfeitas. Apenas informativo, como os erros.
  final int hintsUsed;

  /// Células cuja dica já contou em [hintsUsed]. Cada uma conta uma vez só:
  /// fechar e reabrir a explicação, ver o número ou desfazer não conta de novo.
  final Set<int> hintedCells;

  /// Jogadas feitas, a mais recente no fim.
  final List<BoardDelta> undoStack;

  /// Jogadas desfeitas, a próxima a refazer no fim.
  final List<BoardDelta> redoStack;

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

  /// Quantos [n] ainda faltam colocar, de 0 a 9. Com [countMistakes], os
  /// errados também contam como colocados, para o número não denunciar um
  /// erro a quem desligou o destaque de erros (D80).
  int remaining(int n, {required bool countMistakes}) {
    final placed = countMistakes
        ? board.cells.where((c) => c.value == n).length
        : correctCount(n);
    return placed >= 9 ? 0 : 9 - placed;
  }

  /// Aplica um novo tabuleiro como jogada: a diferença para o atual vai para
  /// a pilha de desfazer e a pilha de refazer é descartada.
  GameSession applyMove(Board next, {int mistakesAdded = 0}) => copyWith(
    board: next,
    undoStack: [...undoStack, BoardDelta.between(board, next)],
    redoStack: const [],
    mistakes: mistakes + mistakesAdded,
  );

  /// Conta a dica da célula [index], se ela ainda não contou.
  GameSession countHint(int index) => hintedCells.contains(index)
      ? this
      : copyWith(
          hintsUsed: hintsUsed + 1,
          hintedCells: {...hintedCells, index},
        );

  /// Primeira regra violada pela sessão, ou `null` se estiver coerente.
  ///
  /// Regras: a solução é uma grade de Sudoku completa e válida; toda pista é
  /// igual à solução; célula com número não tem rascunho; o histórico não mexe
  /// em pistas e cada passo dele parte do tabuleiro em que o anterior parou,
  /// para trás e para a frente. Usada ao carregar um
  /// arquivo salvo, que pode ter sido adulterado ou gravado por um bug.
  String? invariantViolation() {
    if (!_isValidGrid(solution)) return 'solução inválida';
    for (var i = 0; i < Board.cellCount; i++) {
      final cell = board[i];
      if (cell.isGiven && cell.value != solution[i]) {
        return 'pista diferente da solução na célula $i';
      }
      if (_hasNumberAndNotes(cell)) return 'célula $i com número e rascunho';
    }
    final history =
        _historyViolation(undoStack, forward: false) ??
        _historyViolation(redoStack, forward: true);
    if (history != null) return history;
    if (mistakes < 0 || hintsUsed < 0 || elapsed.isNegative) {
      return 'contadores negativos';
    }
    if (hintedCells.any((i) => i < 0 || i >= Board.cellCount)) {
      return 'dica fora do tabuleiro';
    }
    return null;
  }

  static bool _hasNumberAndNotes(Cell c) => !c.isEmpty && c.hasNotes;

  /// Percorre [stack] a partir do tabuleiro atual, do passo mais próximo ao
  /// mais distante.
  String? _historyViolation(List<BoardDelta> stack, {required bool forward}) {
    final cells = List<Cell>.of(board.cells);
    for (final delta in stack.reversed) {
      for (final c in delta.changes) {
        if (c.index < 0 || c.index >= Board.cellCount) {
          return 'histórico fora do tabuleiro';
        }
        final (from, to) = forward ? (c.before, c.after) : (c.after, c.before);
        if (from.isGiven || to.isGiven || cells[c.index].isGiven) {
          return 'histórico muda pistas';
        }
        if (cells[c.index] != from) return 'histórico não bate';
        if (_hasNumberAndNotes(to)) {
          return 'célula ${c.index} com número e rascunho';
        }
        cells[c.index] = to;
      }
    }
    return null;
  }

  static bool _isValidGrid(List<int> grid) {
    final rows = List<int>.filled(9, 0);
    final cols = List<int>.filled(9, 0);
    final boxes = List<int>.filled(9, 0);
    for (var i = 0; i < Board.cellCount; i++) {
      final v = grid[i];
      if (v < 1 || v > 9) return false;
      final bit = 1 << v;
      final r = Board.rowOf(i);
      final c = Board.colOf(i);
      final b = Board.boxOf(i);
      if ((rows[r] | cols[c] | boxes[b]) & bit != 0) return false;
      rows[r] |= bit;
      cols[c] |= bit;
      boxes[b] |= bit;
    }
    return true;
  }

  GameSession copyWith({
    Board? board,
    Duration? elapsed,
    bool? isPaused,
    int? mistakes,
    int? hintsUsed,
    Set<int>? hintedCells,
    List<BoardDelta>? undoStack,
    List<BoardDelta>? redoStack,
  }) => GameSession(
    difficulty: difficulty,
    technique: technique,
    board: board ?? this.board,
    solution: solution,
    elapsed: elapsed ?? this.elapsed,
    isPaused: isPaused ?? this.isPaused,
    mistakes: mistakes ?? this.mistakes,
    hintsUsed: hintsUsed ?? this.hintsUsed,
    hintedCells: hintedCells ?? this.hintedCells,
    undoStack: undoStack ?? this.undoStack,
    redoStack: redoStack ?? this.redoStack,
  );

  @override
  bool operator ==(Object other) =>
      other is GameSession &&
      other.difficulty == difficulty &&
      other.technique == technique &&
      other.board == board &&
      _listEquals(other.solution, solution) &&
      other.elapsed == elapsed &&
      other.isPaused == isPaused &&
      other.mistakes == mistakes &&
      other.hintsUsed == hintsUsed &&
      other.hintedCells.length == hintedCells.length &&
      other.hintedCells.containsAll(hintedCells) &&
      _listEquals(other.undoStack, undoStack) &&
      _listEquals(other.redoStack, redoStack);

  @override
  int get hashCode => Object.hash(
    difficulty,
    technique,
    board,
    Object.hashAll(solution),
    elapsed,
    isPaused,
    mistakes,
    hintsUsed,
    Object.hashAllUnordered(hintedCells),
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
