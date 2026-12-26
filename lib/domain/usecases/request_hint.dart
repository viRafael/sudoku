import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/game_session.dart';

/// Resultado de uma dica: a sessão nova e a célula revelada, ou `null` se
/// não havia o que revelar.
@immutable
final class HintResult {
  const new(this.session, this.index);

  final GameSession session;
  final int? index;
}

/// Revela o valor da solução como número definitivo, sem limite de uso.
///
/// Qual célula:
/// 1. a selecionada, se estiver vazia ou errada;
/// 2. senão, a primeira célula com número errado (um erro esquecido impede
///    qualquer dedução honesta);
/// 3. senão, uma célula que dá para deduzir agora (só um número cabe nela,
///    ou é o único lugar de um número na linha, coluna ou bloco), para a dica
///    mostrar o próximo passo e não um valor do fim do jogo (JE-10);
/// 4. senão, a primeira vazia na ordem de leitura.
///
/// A dica conta uma vez por célula em [GameSession.hintsUsed], não conta como
/// erro, limpa o
/// número revelado do rascunho dos vizinhos e pode ser desfeita.
class RequestHint {
  const new();

  HintResult call(GameSession session, {int? selected}) {
    if (session.isPaused || session.isCompleted) {
      return HintResult(session, null);
    }
    final index = (selected != null && _needsHelp(session, selected))
        ? selected
        : _firstWrong(session) ??
              _deducibleCell(session) ??
              _firstNeedingHelp(session);
    if (index == null) return HintResult(session, null);
    final next = session.board.placeAndClearPeerNotes(
      index,
      session.solution[index],
    );
    return HintResult(session.applyMove(next).countHint(index), index);
  }

  static bool _needsHelp(GameSession s, int i) =>
      !s.board[i].isGiven && s.board[i].value != s.solution[i];

  static int? _firstWrong(GameSession s) {
    for (var i = 0; i < Board.cellCount; i++) {
      if (s.isMistakeAt(i)) return i;
    }
    return null;
  }

  static int? _firstNeedingHelp(GameSession s) {
    for (var i = 0; i < Board.cellCount; i++) {
      if (_needsHelp(s, i)) return i;
    }
    return null;
  }

  /// Célula vazia resolvível por single (naked ou hidden), olhando só os
  /// números do tabuleiro. Chamada quando não há erros no tabuleiro.
  static int? _deducibleCell(GameSession s) {
    const all = 0x3FE; // bits 1..9
    final used = List<int>.filled(27, 0); // 9 linhas, 9 colunas, 9 blocos
    for (var i = 0; i < Board.cellCount; i++) {
      final v = s.board[i].value;
      if (v == 0) continue;
      used[Board.rowOf(i)] |= 1 << v;
      used[9 + Board.colOf(i)] |= 1 << v;
      used[18 + Board.boxOf(i)] |= 1 << v;
    }
    int candidates(int i) =>
        all &
        ~(used[Board.rowOf(i)] |
            used[9 + Board.colOf(i)] |
            used[18 + Board.boxOf(i)]);

    // Naked single: a célula tem um só candidato.
    for (var i = 0; i < Board.cellCount; i++) {
      if (!s.board[i].isEmpty) continue;
      final c = candidates(i);
      if (c != 0 && c & (c - 1) == 0) return i;
    }
    // Hidden single: o número só cabe numa célula da unidade.
    for (var unit = 0; unit < 27; unit++) {
      final cells = _unitCells[unit];
      for (var v = 1; v <= 9; v++) {
        if (used[unit] & (1 << v) != 0) continue;
        int? only;
        var count = 0;
        for (final i in cells) {
          if (s.board[i].isEmpty && candidates(i) & (1 << v) != 0) {
            only = i;
            count++;
            if (count > 1) break;
          }
        }
        if (count == 1) return only;
      }
    }
    return null;
  }

  static final List<List<int>> _unitCells = [
    for (var r = 0; r < 9; r++) [for (var c = 0; c < 9; c++) r * 9 + c],
    for (var c = 0; c < 9; c++) [for (var r = 0; r < 9; r++) r * 9 + c],
    for (var b = 0; b < 9; b++)
      [
        for (var k = 0; k < 9; k++)
          (b ~/ 3) * 27 + (b % 3) * 3 + (k ~/ 3) * 9 + k % 3,
      ],
  ];
}
