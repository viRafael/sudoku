import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';

/// Nós do leitor de tela sobre o tabuleiro, um por célula.
///
/// Cada célula oferece ações para pular ao bloco ou à linha vizinha, mantendo
/// a posição: com elas e o gesto comum de ir à próxima célula, qualquer uma
/// fica a poucos gestos (#7). As ações dão a volta nas bordas.
///
/// São widgets, e não a semântica do `CustomPainter`, porque ela não aceita
/// ações personalizadas nem mudar o foco do leitor.
class BoardSemantics extends StatefulWidget {
  const new({
    required this.selected,
    required this.labelFor,
    required this.onTap,
    super.key,
  });

  final int? selected;
  final String Function(int index) labelFor;
  final ValueChanged<int> onTap;

  /// Mesma posição no bloco que está [step] blocos adiante, na ordem de
  /// leitura.
  static int jumpBox(int index, int step) {
    final box = (Board.boxOf(index) + step) % 9;
    final row = box ~/ 3 * 3 + Board.rowOf(index) % 3;
    final col = box % 3 * 3 + Board.colOf(index) % 3;
    return row * 9 + col;
  }

  /// Mesma coluna, [step] linhas abaixo.
  static int jumpRow(int index, int step) =>
      (index + step * 9) % Board.cellCount;

  @override
  State<BoardSemantics> createState() => _BoardSemanticsState();
}

class _BoardSemanticsState extends State<BoardSemantics> {
  final List<GlobalKey> _keys = List.generate(
    Board.cellCount,
    (_) => GlobalKey(),
  );

  void _focus(int index) => _keys[index].currentContext
      ?.findRenderObject()
      ?.sendSemanticsEvent(const FocusSemanticEvent());

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final nextBox = CustomSemanticsAction(label: l.nextBox);
    final previousBox = CustomSemanticsAction(label: l.previousBox);
    final nextRow = CustomSemanticsAction(label: l.nextRow);
    final previousRow = CustomSemanticsAction(label: l.previousRow);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = constraints.biggest.shortestSide / 9;
        return Stack(
          children: [
            for (var i = 0; i < Board.cellCount; i++)
              Positioned(
                left: Board.colOf(i) * cell,
                top: Board.rowOf(i) * cell,
                width: cell,
                height: cell,
                child: Semantics(
                  key: _keys[i],
                  container: true,
                  button: true,
                  selected: i == widget.selected,
                  label: widget.labelFor(i),
                  onTap: () => widget.onTap(i),
                  customSemanticsActions: {
                    nextBox: () => _focus(BoardSemantics.jumpBox(i, 1)),
                    previousBox: () => _focus(BoardSemantics.jumpBox(i, -1)),
                    nextRow: () => _focus(BoardSemantics.jumpRow(i, 1)),
                    previousRow: () => _focus(BoardSemantics.jumpRow(i, -1)),
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
