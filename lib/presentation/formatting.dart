import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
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
