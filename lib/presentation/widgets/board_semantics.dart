import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/variant.dart';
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
    this.variant = Variant.classic,
    super.key,
  });

  final Variant variant;
  final int? selected;
  final String Function(int index) labelFor;
  final ValueChanged<int> onTap;

  /// Mesma posição no bloco que está [step] blocos adiante, na ordem de
  /// leitura.
  static int jumpBox(int index, int step, [Variant v = Variant.classic]) {
    final Variant(:size, :boxRows, :boxCols) = v;
    final across = size ~/ boxCols;
    final box = (v.boxOf(index) + step) % size;
    final row = box ~/ across * boxRows + v.rowOf(index) % boxRows;
    final col = box % across * boxCols + v.colOf(index) % boxCols;
    return row * size + col;
  }

  /// Mesma coluna, [step] linhas abaixo.
  static int jumpRow(int index, int step, [Variant v = Variant.classic]) =>
      (index + step * v.size) % v.cellCount;

  @override
  State<BoardSemantics> createState() => _BoardSemanticsState();
}

class _BoardSemanticsState extends State<BoardSemantics> {
  // A variante não muda durante a partida.
  late final List<GlobalKey> _keys = List.generate(
    widget.variant.cellCount,
    (_) => GlobalKey(),
  );

  void _focus(int index) => _keys[index].currentContext
      ?.findRenderObject()
      ?.sendSemanticsEvent(const FocusSemanticEvent());

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final v = widget.variant;
    final nextBox = CustomSemanticsAction(label: l.nextBox);
    final previousBox = CustomSemanticsAction(label: l.previousBox);
    final nextRow = CustomSemanticsAction(label: l.nextRow);
    final previousRow = CustomSemanticsAction(label: l.previousRow);
    return LayoutBuilder(
      builder: (context, constraints) {
        final cell = constraints.biggest.shortestSide / v.size;
        return Stack(
          children: [
            for (var i = 0; i < v.cellCount; i++)
              Positioned(
                left: v.colOf(i) * cell,
                top: v.rowOf(i) * cell,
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
                    nextBox: () => _focus(BoardSemantics.jumpBox(i, 1, v)),
                    previousBox: () => _focus(BoardSemantics.jumpBox(i, -1, v)),
                    nextRow: () => _focus(BoardSemantics.jumpRow(i, 1, v)),
                    previousRow: () => _focus(BoardSemantics.jumpRow(i, -1, v)),
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}
