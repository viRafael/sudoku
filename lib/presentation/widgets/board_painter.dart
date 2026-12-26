import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';

/// Desenha o tabuleiro 9×9: destaques, linhas finas e grossas, números,
/// rascunho e a seleção.
class BoardPainter extends CustomPainter {
  new({
    required this.session,
    required this.tokens,
    required this.fontFamily,
    required this.selected,
    required this.highlightNumber,
    required this.showErrors,
    required this.highlightUnits,
    required this.semanticLabelFor,
    required this.onCellTap,
    this.conflicts = const {},
    this.focusUnit,
    this.enterCell,
    this.enterScale = 1,
    this.selectScale = 1,
    this.pulseCell,
    this.pulse = 0,
  });

  final GameSession session;
  final SudokuTokens tokens;

  /// Fonte do tema (a do sistema); o painter não herda estilos de texto.
  final String? fontFamily;
  final int? selected;
  final int? highlightNumber;
  final bool showErrors;

  /// Destaca a linha, a coluna e o bloco da célula selecionada (RF07).
  final bool highlightUnits;
  final String Function(int index) semanticLabelFor;
  final ValueChanged<int> onCellTap;

  /// Células com número repetido, a marcar.
  final Set<int> conflicts;

  /// Linha (0 a 8), coluna (9 a 17) ou bloco (18 a 26) contornado pela dica.
  final int? focusUnit;

  /// Célula cujo número está entrando, e a escala (0,9 a 1) dele.
  final int? enterCell;
  final double enterScale;

  /// Escala (0,9 a 1) do quadrado da seleção, ao mudar de célula.
  final double selectScale;

  /// Célula que acabou de mudar por dica, desfazer ou refazer, e a
  /// intensidade (0 a 1) do anel que a marca por um instante (NU-12).
  final int? pulseCell;
  final double pulse;

  static const double thinLine = 1;

  /// As linhas dos blocos são três vezes mais grossas que as finas: com as
  /// finas em 3:1, é a espessura que mantém os blocos em primeiro plano.
  static const double thickLine = 3;

  /// Índice da célula sob [position], ou `null` fora do tabuleiro.
  static int? cellAt(Offset position, Size size) {
    if (position.dx < 0 ||
        position.dy < 0 ||
        position.dx >= size.width ||
        position.dy >= size.height) {
      return null;
    }
    final col = (position.dx / (size.width / 9)).floor().clamp(0, 8);
    final row = (position.dy / (size.height / 9)).floor().clamp(0, 8);
    return row * 9 + col;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 9;
    final fill = Paint()..style = PaintingStyle.fill;

    canvas.drawRect(Offset.zero & size, fill..color = tokens.surface);

    // Destaques de fundo.
    for (var i = 0; i < Board.cellCount; i++) {
      final color = backgroundFor(i);
      if (color == null) continue;
      final rect = i == selected ? _selectedRect(i, cell) : _rect(i, cell);
      canvas.drawRect(rect, fill..color = color);
    }

    _drawGrid(canvas, size, cell);

    // Seleção: borda de 2px em ink, por dentro da célula.
    final sel = selected;
    if (sel != null) {
      canvas.drawRect(
        _selectedRect(sel, cell).deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = tokens.ink,
      );
    }

    final unit = focusUnit;
    if (unit != null) {
      canvas.drawRect(
        _unitRect(unit, cell).deflate(1.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = tokens.accent,
      );
    }

    final pc = pulseCell;
    if (pc != null && pulse > 0) {
      canvas.drawRect(
        _rect(pc, cell).deflate(2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = tokens.accent.withValues(alpha: pulse),
      );
    }

    for (var i = 0; i < Board.cellCount; i++) {
      final c = session.board[i];
      if (!c.isEmpty) {
        _drawNumber(canvas, i, cell);
        if (conflicts.contains(i)) _drawConflictMark(canvas, i, cell);
      } else if (c.hasNotes) {
        _drawNotes(canvas, i, cell);
      }
    }
  }

  /// Cor de fundo da célula [i], ou `null` se ela não tem destaque.
  @visibleForTesting
  Color? backgroundFor(int i) {
    if (i == selected) return tokens.selectedCell;
    if (conflicts.contains(i)) return tokens.conflict;
    final value = session.board[i].value;
    final hl = highlightNumber;
    if (hl != null && value == hl) return tokens.sameNumber;
    final sel = selected;
    if (highlightUnits && sel != null && Board.sharesUnit(sel, i)) {
      return tokens.highlight;
    }
    return null;
  }

  void _drawGrid(Canvas canvas, Size size, double cell) {
    final thin = Paint()
      ..color = tokens.gridLine
      ..strokeWidth = thinLine;
    final thick = Paint()
      ..color = tokens.ink
      ..strokeWidth = thickLine;
    for (var k = 1; k < 9; k++) {
      if (k % 3 == 0) continue;
      final p = k * cell;
      canvas
        ..drawLine(Offset(p, 0), Offset(p, size.height), thin)
        ..drawLine(Offset(0, p), Offset(size.width, p), thin);
    }
    for (final k in const [3, 6]) {
      final p = k * cell;
      canvas
        ..drawLine(Offset(p, 0), Offset(p, size.height), thick)
        ..drawLine(Offset(0, p), Offset(size.width, p), thick);
    }
    canvas.drawRect(
      (Offset.zero & size).deflate(thickLine / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickLine
        ..color = tokens.ink,
    );
  }

  void _drawNumber(Canvas canvas, int i, double cell) {
    final c = session.board[i];
    final isError = showErrors && session.isMistakeAt(i);
    final onSelected = i == selected;
    // Pistas em ink; números do jogador em inkEntry (DS-03).
    final color = isError
        ? (onSelected ? tokens.errorOnSelected : tokens.error)
        : c.isGiven
        ? (onSelected ? tokens.onSelectedCell : tokens.ink)
        : (onSelected ? tokens.inkEntryOnSelected : tokens.inkEntry);
    // Erro nunca depende só da cor: fica em negrito e sublinhado.
    final style = SudokuTokens.boardNumber.copyWith(
      fontFamily: fontFamily,
      fontSize: math.min(28, cell * 0.66),
      color: color,
      fontWeight: c.isGiven
          ? FontWeight.w600
          : (isError ? FontWeight.w700 : FontWeight.w500),
      decoration: isError ? TextDecoration.underline : null,
      decorationColor: color,
      decorationThickness: 2,
    );
    final center = _rect(i, cell).center;
    if (i != enterCell || enterScale == 1) {
      _drawText(canvas, '${c.value}', style, center);
      return;
    }
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(enterScale);
    _drawText(canvas, '${c.value}', style, Offset.zero);
    canvas.restore();
  }

  /// Triângulo no canto: o número repetido não depende só da cor de fundo.
  void _drawConflictMark(Canvas canvas, int i, double cell) {
    final corner = _rect(i, cell).deflate(2).topRight;
    final side = cell * 0.22;
    canvas.drawPath(
      Path()
        ..moveTo(corner.dx, corner.dy)
        ..relativeLineTo(-side, 0)
        ..relativeLineTo(side, side)
        ..close(),
      Paint()..color = i == selected ? tokens.onSelectedCell : tokens.ink,
    );
  }

  void _drawNotes(Canvas canvas, int i, double cell) {
    final rect = _rect(i, cell);
    final mini = cell / 3;
    final onSelected = i == selected;
    final base = SudokuTokens.boardPencil.copyWith(
      fontFamily: fontFamily,
      fontSize: math.min(13, cell * 0.3),
      color: onSelected ? tokens.onSelectedCell : tokens.inkMuted,
    );
    for (final n in session.board[i].noteList) {
      final r = (n - 1) ~/ 3;
      final col = (n - 1) % 3;
      final center = Offset(
        rect.left + mini * col + mini / 2,
        rect.top + mini * r + mini / 2,
      );
      // O candidato do número destacado também acende (JE-06).
      final lit = n == highlightNumber;
      if (lit && !onSelected) {
        canvas.drawCircle(
          center,
          mini * 0.46,
          Paint()..color = tokens.sameNumber,
        );
      }
      final style = lit
          ? base.copyWith(
              fontWeight: FontWeight.w700,
              color: onSelected ? tokens.inkEntryOnSelected : tokens.inkEntry,
            )
          : base;
      _drawText(canvas, '$n', style, center);
    }
  }

  static void _drawText(
    Canvas canvas,
    String text,
    TextStyle style,
    Offset center,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(canvas, center - Offset(painter.width / 2, painter.height / 2))
      ..dispose();
  }

  Rect _selectedRect(int i, double cell) =>
      _rect(i, cell).deflate(cell * (1 - selectScale) / 2);

  static Rect _unitRect(int unit, double cell) {
    final n = unit % 9;
    return switch (unit ~/ 9) {
      0 => Rect.fromLTWH(0, n * cell, 9 * cell, cell),
      1 => Rect.fromLTWH(n * cell, 0, cell, 9 * cell),
      _ => Rect.fromLTWH(
        n % 3 * 3 * cell,
        n ~/ 3 * 3 * cell,
        3 * cell,
        3 * cell,
      ),
    };
  }

  static Rect _rect(int i, double cell) =>
      Rect.fromLTWH((i % 9) * cell, (i ~/ 9) * cell, cell, cell);

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final cell = size.width / 9;
    return [
      for (var i = 0; i < Board.cellCount; i++)
        CustomPainterSemantics(
          key: ValueKey<int>(i),
          rect: _rect(i, cell),
          properties: SemanticsProperties(
            label: semanticLabelFor(i),
            selected: i == selected,
            button: true,
            textDirection: TextDirection.ltr,
            onTap: () => onCellTap(i),
          ),
        ),
    ];
  };

  @override
  bool shouldRepaint(BoardPainter oldDelegate) =>
      oldDelegate.session.board != session.board ||
      oldDelegate.tokens != tokens ||
      oldDelegate.fontFamily != fontFamily ||
      oldDelegate.selected != selected ||
      oldDelegate.highlightNumber != highlightNumber ||
      oldDelegate.highlightUnits != highlightUnits ||
      oldDelegate.showErrors != showErrors ||
      !setEquals(oldDelegate.conflicts, conflicts) ||
      oldDelegate.focusUnit != focusUnit ||
      oldDelegate.enterCell != enterCell ||
      oldDelegate.enterScale != enterScale ||
      oldDelegate.selectScale != selectScale ||
      oldDelegate.pulseCell != pulseCell ||
      oldDelegate.pulse != pulse;

  @override
  bool shouldRebuildSemantics(BoardPainter oldDelegate) =>
      oldDelegate.session.board != session.board ||
      oldDelegate.selected != selected ||
      oldDelegate.showErrors != showErrors ||
      oldDelegate.semanticLabelFor != semanticLabelFor;
}
