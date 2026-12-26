import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/settings_controller.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/board_painter.dart';

/// Tabuleiro quadrado que ocupa o maior espaço disponível. O toque é
/// convertido em índice de célula pela posição.
///
/// Depois de uma dica, desfazer ou refazer, um anel marca por um instante a
/// célula que mudou (NU-12).
class SudokuBoard extends ConsumerStatefulWidget {
  const new({super.key});

  static const boardKey = Key('sudoku-board');

  @override
  ConsumerState<SudokuBoard> createState() => _SudokuBoardState();
}

class _SudokuBoardState extends ConsumerState<SudokuBoard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  int? _pulseCell;

  static const Set<GameEventKind> _pulsing = {
    GameEventKind.hint,
    GameEventKind.undone,
    GameEventKind.redone,
  };

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(gameControllerProvider.select((s) => s?.event), (_, event) {
      if (event == null || !_pulsing.contains(event.kind)) return;
      if (MediaQuery.disableAnimationsOf(context)) return;
      if (event.cell == null) return;
      setState(() => _pulseCell = event.cell);
      _pulse.forward(from: 0);
    });
    final state = ref.watch(gameControllerProvider);
    if (state == null) return const SizedBox.shrink();
    final (showErrors, sameNumbers, units, showConflicts) = ref.watch(
      settingsControllerProvider.select(
        (s) => (
          s.highlightErrors,
          s.highlightSameNumbers,
          s.highlightUnits,
          s.highlightConflicts,
        ),
      ),
    );
    final controller = ref.read(gameControllerProvider.notifier);
    final tokens = SudokuTokens.of(context);
    final l = AppLocalizations.of(context);
    final session = state.session;

    final conflicts = showConflicts ? session.board.conflicts : const <int>{};

    String labelFor(int i) => describeCell(
      l,
      session,
      i,
      showErrors: showErrors,
      showConflicts: showConflicts,
    );

    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size.square(constraints.biggest.shortestSide);
          return GestureDetector(
            key: SudokuBoard.boardKey,
            behavior: HitTestBehavior.opaque,
            // As células já têm nós de acessibilidade próprios; o detector
            // não cria um nó sem rótulo por cima delas (QA-06).
            excludeFromSemantics: true,
            onTapDown: (details) {
              final index = BoardPainter.cellAt(details.localPosition, size);
              if (index != null) controller.selectCell(index);
            },
            child: AnimatedBuilder(
              animation: _pulse,
              builder: (context, _) => CustomPaint(
                size: size,
                painter: BoardPainter(
                  session: session,
                  tokens: tokens,
                  fontFamily: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.fontFamily,
                  // Pausado, sem seleção nem destaque (DS-08).
                  selected: session.isPaused ? null : state.selected,
                  highlightNumber: session.isPaused || !sameNumbers
                      ? null
                      : state.highlightNumber,
                  highlightUnits: units,
                  conflicts: conflicts,
                  focusUnit: session.isPaused ? null : state.clue?.unit,
                  showErrors: showErrors,
                  semanticLabelFor: labelFor,
                  onCellTap: controller.selectCell,
                  pulseCell: _pulseCell,
                  pulse: _pulse.isAnimating
                      ? Curves.easeOut.transform(1 - _pulse.value)
                      : 0,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
