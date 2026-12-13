import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/settings_controller.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/board_painter.dart';

/// Tabuleiro quadrado que ocupa o maior espaço disponível. O toque é
/// convertido em índice de célula pela posição.
class SudokuBoard extends ConsumerWidget {
  const new({super.key});

  static const boardKey = Key('sudoku-board');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameControllerProvider);
    if (state == null) return const SizedBox.shrink();
    final showErrors = ref.watch(
      settingsControllerProvider.select((s) => s.highlightErrors),
    );
    final controller = ref.read(gameControllerProvider.notifier);
    final tokens = SudokuTokens.of(context);
    final l = AppLocalizations.of(context);
    final session = state.session;

    String labelFor(int i) {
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
      return '$where: $what';
    }

    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size.square(constraints.biggest.shortestSide);
          return GestureDetector(
            key: boardKey,
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) {
              final index = BoardPainter.cellAt(details.localPosition, size);
              if (index != null) controller.selectCell(index);
            },
            child: CustomPaint(
              size: size,
              painter: BoardPainter(
                session: session,
                tokens: tokens,
                fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
                selected: state.selected,
                highlightNumber: state.highlightNumber,
                showErrors: showErrors,
                semanticLabelFor: labelFor,
                onCellTap: controller.selectCell,
              ),
            ),
          );
        },
      ),
    );
  }
}
