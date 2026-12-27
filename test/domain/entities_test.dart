import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/cell.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/domain/usecases/place_number.dart';

import '../support/fakes.dart';

void main() {
  group('Cell', () {
    test('anotações ligam e desligam', () {
      final cell = Cell.empty.toggleNote(3).toggleNote(7);
      expect(cell.noteList, [3, 7]);
      expect(cell.hasNote(3), isTrue);
      expect(cell.toggleNote(3).noteList, [7]);
    });

    test('número definitivo descarta o rascunho', () {
      final cell = Cell.empty.toggleNote(1).withValue(5);
      expect(cell.value, 5);
      expect(cell.hasNotes, isFalse);
    });

    test('rejeita candidato fora de 1 a 9', () {
      expect(() => Cell.empty.toggleNote(0), throwsRangeError);
      expect(() => Cell.empty.hasNote(10), throwsRangeError);
    });

    test('compara por valor', () {
      expect(const Cell(value: 2), const Cell(value: 2));
      expect(const Cell.given(2), isNot(const Cell(value: 2)));
      expect(const Cell.given(4).toString(), 'Cell.given(4)');
    });
  });

  group('Board', () {
    test('monta células fixas a partir das pistas', () {
      final board = Board.fromGivens(puzzleGivens);
      expect(board[0], const Cell.given(5));
      expect(board[2], Cell.empty);
      expect(board.values, puzzleGivens);
    });

    test('replace não altera o original', () {
      final board = Board.fromGivens(puzzleGivens);
      final next = board.replace(2, const Cell(value: 4));
      expect(board[2], Cell.empty);
      expect(next[2].value, 4);
      expect(board == next, isFalse);
      expect(board, Board.fromGivens(puzzleGivens));
    });

    test('rejeita tamanho diferente de 81', () {
      expect(() => Board(const [Cell.empty]), throwsArgumentError);
    });

    test('conflitos: só números repetidos na mesma unidade', () {
      final board = Board.fromGivens(puzzleGivens);
      expect(board.conflicts, isEmpty);
      // 5 na célula 2: repete a pista 5 da célula 0 (linha e bloco).
      expect(board.replace(2, const Cell(value: 5)).conflicts, {0, 2});
      // 1 na célula 2 está errado, mas não repete nada: não denuncia.
      expect(puzzleSolution[2], isNot(1));
      expect(board.replace(2, const Cell(value: 1)).conflicts, isEmpty);
    });

    test('geometria de linha, coluna e bloco', () {
      expect(Variant.classic.rowOf(40), 4);
      expect(Variant.classic.colOf(40), 4);
      expect(Variant.classic.boxOf(40), 4);
      expect(Variant.classic.boxOf(80), 8);
      expect(Variant.classic.sharesUnit(0, 8), isTrue); // linha
      expect(Variant.classic.sharesUnit(0, 72), isTrue); // coluna
      expect(Variant.classic.sharesUnit(0, 20), isTrue); // bloco
      expect(Variant.classic.sharesUnit(0, 40), isFalse);
    });
  });

  group('GameSession', () {
    test('partida nova não está concluída nem pausada', () {
      final s = newSession();
      expect(s.isCompleted, isFalse);
      expect(s.isPaused, isFalse);
      expect(s.mistakes, 0);
      expect(s.canUndo, isFalse);
    });

    test('conta números corretos e completos', () {
      final s = newSession();
      expect(s.correctCount(5), 3);
      expect(s.isNumberComplete(5), isFalse);
      final full = GameSession.start(
        difficulty: Difficulty.easy,
        givens: puzzleSolution,
        solution: puzzleSolution,
      );
      expect(full.isNumberComplete(5), isTrue);
      expect(full.isCompleted, isTrue);
    });

    test('quantos faltam: errados só contam quando pedido', () {
      final s = newSession();
      expect(s.remaining(5, countMistakes: false), 6);
      final wrong = const PlaceNumber()(s, 2, 5); // vale 4
      expect(wrong.remaining(5, countMistakes: false), 6);
      expect(wrong.remaining(5, countMistakes: true), 5);
    });

    test('rejeita solução com tamanho errado', () {
      expect(
        () => GameSession.start(
          difficulty: Difficulty.easy,
          givens: puzzleGivens,
          solution: const [1],
        ),
        throwsArgumentError,
      );
    });

    test('igualdade considera tabuleiro e pilhas', () {
      expect(newSession(), newSession());
      expect(newSession().hashCode, newSession().hashCode);
      expect(newSession().copyWith(mistakes: 1), isNot(newSession()));
    });
  });

  test('Difficulty tem faixas crescentes de dificuldade', () {
    const levels = Difficulty.values;
    for (var i = 1; i < levels.length; i++) {
      // Nota: faixas sem sobreposição. Pistas: cada vez menos.
      expect(levels[i].minScore, greaterThan(levels[i - 1].maxScore));
      expect(levels[i].minClues, lessThan(levels[i - 1].minClues));
      expect(levels[i].maxClues, lessThan(levels[i - 1].maxClues));
    }
  });

  test('Settings.copyWith e igualdade', () {
    const s = Settings.defaults;
    expect(s.theme, AppTheme.light);
    expect(s.language, AppLanguage.system);
    expect(s.sound, isFalse);
    final t = s.copyWith(theme: AppTheme.dark, sound: true);
    expect(t, isNot(s));
    expect(t.copyWith(theme: AppTheme.light, sound: false), s);
    expect(t.hashCode, isNot(s.hashCode));
  });
}
