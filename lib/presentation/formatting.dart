import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint_clue.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';

/// Tempo de jogo como `mm:ss`, ou `h:mm:ss` a partir de uma hora.
String formatElapsed(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:$m:$s' : '$m:$s';
}

/// Nome do nível no idioma atual.
String difficultyLabel(BuildContext context, Difficulty d) {
  final l = AppLocalizations.of(context);
  return switch (d) {
    Difficulty.easy => l.levelEasy,
    Difficulty.medium => l.levelMedium,
    Difficulty.hard => l.levelHard,
    Difficulty.expert => l.levelExpert,
  };
}

/// Primeiro passo da dica: "Pointing: olhe o bloco 4".
String describeClue(AppLocalizations l, HintClue clue) {
  final technique = l.hintTechnique(clue.technique.name);
  final n = clue.unit % 9 + 1;
  return switch (clue.unit ~/ 9) {
    0 => l.hintAtRow(technique, n),
    1 => l.hintAtColumn(technique, n),
    _ => l.hintAtBox(technique, n),
  };
}

/// Descrição da célula para o leitor de tela: "Linha 1, coluna 3: 4".
String describeCell(
  AppLocalizations l,
  GameSession session,
  int i, {
  required bool showErrors,
  bool showConflicts = false,
}) {
  final c = session.board[i];
  final where = l.cellLabel(Board.rowOf(i) + 1, Board.colOf(i) + 1);
  final String what;
  if (c.isGiven) {
    what = l.cellGiven(c.value);
  } else if (!c.isEmpty) {
    what = showErrors && session.isMistakeAt(i)
        ? l.cellWrong(c.value)
        : '${c.value}';
  } else if (c.hasNotes) {
    what = l.cellNotes(c.noteList.join(' '));
  } else {
    what = l.cellEmpty;
  }
  final text = '$where: $what';
  final repeated =
      showConflicts &&
      !c.isEmpty &&
      Board.peersOf(i).any((p) => session.board[p].value == c.value);
  return repeated ? l.cellRepeated(text) : text;
}
