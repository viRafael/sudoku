import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/settings_controller.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/hint_text.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/board_painter.dart';
import 'package:sudoku/presentation/widgets/board_semantics.dart';

/// Tabuleiro quadrado que ocupa o maior espaço disponível. O toque é
/// convertido em índice de célula pela posição.
///
/// Depois de uma dica, desfazer ou refazer, um anel marca por um instante a
/// célula que mudou (NU-12). O número que entra e o quadrado da seleção crescem
/// de 90% a 100% em 120 ms. Nada disso anima se o sistema pede menos animação.
class SudokuBoard extends ConsumerStatefulWidget {
  const new({super.key});

  static const boardKey = Key('sudoku-board');

  @override
  ConsumerState<SudokuBoard> createState() => _SudokuBoardState();
}

class _SudokuBoardState extends ConsumerState<SudokuBoard>
    with TickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  int? _pulseCell;

  // Paradas no fim: escala 1.
  late final AnimationController _enter = _quick();
  late final AnimationController _select = _quick();
  int? _enterCell;

  AnimationController _quick() => AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 120),
    value: 1,
  );

  static double _scale(AnimationController c) =>
      0.9 + 0.1 * Curves.easeOut.transform(c.value);

  static const Set<GameEventKind> _pulsing = {
    GameEventKind.hint,
    GameEventKind.undone,
    GameEventKind.redone,
  };

  /// Eventos que podem pôr um número na célula.
  static const Set<GameEventKind> _entering = {
    GameEventKind.placed,
    GameEventKind.mistake,
    GameEventKind.hint,
    GameEventKind.undone,
    GameEventKind.redone,
  };

  @override
  void dispose() {
    _pulse.dispose();
    _enter.dispose();
    _select.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(gameControllerProvider.select((s) => s?.event), (_, event) {
      final cell = event?.cell;
      if (event == null || cell == null) return;
      if (MediaQuery.disableAnimationsOf(context)) return;
      if (_entering.contains(event.kind)) {
        setState(() => _enterCell = cell);
        _enter.forward(from: 0);
      }
      if (_pulsing.contains(event.kind)) {
        setState(() => _pulseCell = cell);
        _pulse.forward(from: 0);
      }
    });
    ref.listen(gameControllerProvider.select((s) => s?.selected), (_, cell) {
      if (cell == null || MediaQuery.disableAnimationsOf(context)) return;
      _select.forward(from: 0);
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

    // Com a dica aberta, o tabuleiro mostra só o que ela explica: a seleção e
    // o destaque de números voltam quando ela fecha.
    final open = session.isPaused ? null : state.hint;
    final marks = open == null
        ? null
        : _marksFor(open, session, showErrors: showErrors);
    final idle = session.isPaused || open != null;
    final selected = idle ? null : state.selected;

    String labelFor(int i) {
      final cell = describeCell(
        l,
        session,
        i,
        showErrors: showErrors,
        showConflicts: showConflicts,
      );
      return marks == null ? cell : _hintLabel(l, marks, i, cell);
    }

    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size.square(constraints.biggest.shortestSide);
          return GestureDetector(
            key: SudokuBoard.boardKey,
            behavior: HitTestBehavior.opaque,
            // As células têm nós de acessibilidade próprios; o detector
            // não cria um nó sem rótulo por cima delas (QA-06).
            excludeFromSemantics: true,
            onTapDown: (details) {
              final index = BoardPainter.cellAt(details.localPosition, size);
              if (index != null) controller.selectCell(index);
            },
            child: Stack(
              children: [
                AnimatedBuilder(
                  animation: Listenable.merge([_pulse, _enter, _select]),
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
                      selected: selected,
                      highlightNumber: idle
                          ? _hintNumber(open)
                          : sameNumbers
                          ? state.highlightNumber
                          : null,
                      highlightUnits: units,
                      conflicts: conflicts,
                      hint: marks,
                      showErrors: showErrors,
                      enterCell: _enterCell,
                      enterScale: _scale(_enter),
                      selectScale: _scale(_select),
                      pulseCell: _pulseCell,
                      pulse: _pulse.isAnimating
                          ? Curves.easeOut.transform(1 - _pulse.value)
                          : 0,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: BoardSemantics(
                    selected: selected,
                    labelFor: labelFor,
                    onTap: controller.selectCell,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

HintMarks _marksFor(
  OpenHint open,
  GameSession session, {
  required bool showErrors,
}) {
  switch (open.hint) {
    case MistakeHint(:final cell):
      // Com o destaque de erros desligado, só depois de a pessoa pedir.
      return HintMarks(pattern: [if (open.step != null || showErrors) cell]);
    case final LogicHint hint:
      final index = open.step;
      final step = hint.steps[index ?? 0];
      if (index == null) return HintMarks(units: step.units);
      return HintMarks(
        units: step.units,
        pattern: step.pattern,
        candidates: hint.candidatesAt(index, session.board),
        used: step.used.toSet(),
        crossedOut: step.eliminated.toSet(),
        lettered: letteredTechniques.contains(step.technique),
        linked: step.technique == HintTechnique.xyChain,
      );
  }
}

/// Número a destacar no tabuleiro: ver os iguais explica por que ele só cabe
/// num lugar.
int? _hintNumber(OpenHint? open) {
  final index = open?.step;
  final hint = open?.hint;
  if (index == null || hint is! LogicHint) return null;
  final step = hint.steps[index];
  return sameNumberTechniques.contains(step.technique)
      ? step.placement?.value
      : null;
}

/// O que as marcas da dica dizem da célula [i], para o leitor de tela.
String _hintLabel(AppLocalizations l, HintMarks marks, int i, String cell) {
  final candidates = marks.candidates[i];
  if (candidates == null) return cell;
  final order = marks.pattern.indexOf(i);
  final numbers = joinNumbers(l, candidates);
  final label = order < 0
      ? cell
      : marks.lettered
      ? l.hintCellLetter(cell, patternLetter(order), numbers)
      : l.hintCellMarked(cell, numbers);
  final crossed = [
    for (final c in marks.crossedOut)
      if (c.cell == i) c.value,
  ];
  return crossed.isEmpty
      ? label
      : l.hintCellCrossed(label, joinNumbers(l, crossed));
}
