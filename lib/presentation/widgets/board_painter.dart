import 'dart:math' as math;
import 'dart:ui' show ClipOp;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/presentation/hint_text.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';

/// O que a dica marca no tabuleiro. Nada depende só da cor: a região tem
/// contorno grosso, as casas do raciocínio têm borda e, em algumas técnicas,
/// letra, e os números descartados ficam riscados.
@immutable
class HintMarks {
  const new({
    this.units = const [],
    this.pattern = const [],
    this.candidates = const {},
    this.used = const {},
    this.crossedOut = const {},
    this.lettered = false,
    this.linked = false,
  });

  /// O que explica o passo [index] de [hint] em [board].
  factory step(LogicHint hint, int index, Board board) {
    final step = hint.steps[index];
    return HintMarks(
      units: step.units,
      pattern: step.pattern,
      candidates: hint.candidatesAt(index, board),
      used: step.used.toSet(),
      crossedOut: step.eliminated.toSet(),
      lettered: letteredTechniques.contains(step.technique),
      linked: step.technique == HintTechnique.xyChain,
    );
  }

  /// Linhas (0 a 8), colunas (9 a 17), blocos (18 a 26) e diagonais (27 e 28)
  /// contornados.
  final List<int> units;

  /// Células do raciocínio, na ordem das letras.
  final List<int> pattern;

  /// Números possíveis a mostrar em cada célula, no lugar das anotações do
  /// jogador.
  final Map<int, List<int>> candidates;
  final Set<HintCandidate> used;
  final Set<HintCandidate> crossedOut;

  /// Escreve A, B, C… nas células de [pattern].
  final bool lettered;

  /// Liga as células de [pattern] por uma linha, na ordem.
  final bool linked;
}

/// Desenha o tabuleiro: destaques, linhas finas e grossas, diagonais, números,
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
    this.conflicts = const {},
    this.hint,
    this.enterCell,
    this.enterScale = 1,
    this.selectScale = 1,
    this.pulseCell,
    this.pulse = 0,
  });

  final GameSession session;

  Variant get _variant => session.variant;

  final SudokuTokens tokens;

  /// Fonte do tema (a do sistema); o painter não herda estilos de texto.
  final String? fontFamily;
  final int? selected;
  final int? highlightNumber;
  final bool showErrors;

  /// Destaca a linha, a coluna e o bloco da célula selecionada (RF07).
  final bool highlightUnits;

  /// Células com número repetido, a marcar.
  final Set<int> conflicts;

  /// Marcas da dica aberta.
  final HintMarks? hint;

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

  /// Espessura para células de lado [cell]: numa miniatura, as linhas afinam
  /// junto.
  static double _scaled(double width, double cell) =>
      width * math.min(1, cell / 32);

  /// Índice da célula sob [position], ou `null` fora do tabuleiro.
  static int? cellAt(
    Offset position,
    Size size, {
    Variant variant = Variant.classic,
  }) {
    if (position.dx < 0 ||
        position.dy < 0 ||
        position.dx >= size.width ||
        position.dy >= size.height) {
      return null;
    }
    final n = variant.size;
    final col = (position.dx / (size.width / n)).floor().clamp(0, n - 1);
    final row = (position.dy / (size.height / n)).floor().clamp(0, n - 1);
    return row * n + col;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _variant.size;
    final fill = Paint()..style = PaintingStyle.fill;

    canvas.drawRect(Offset.zero & size, fill..color = tokens.surface);

    // Destaques de fundo.
    for (var i = 0; i < _variant.cellCount; i++) {
      final color = backgroundFor(i);
      if (color == null) continue;
      final rect = i == selected ? _selectedRect(i, cell) : _rect(i, cell);
      canvas.drawRect(rect, fill..color = color);
    }

    if (_variant.diagonals) _drawDiagonals(canvas, size, cell);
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

    if (hint case final hint?) _drawHintFrames(canvas, hint, cell);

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

    for (var i = 0; i < _variant.cellCount; i++) {
      final c = session.board[i];
      if (!c.isEmpty) {
        _drawNumber(canvas, i, cell);
        if (conflicts.contains(i)) _drawConflictMark(canvas, i, cell);
      } else if (hint?.candidates[i] case final candidates?) {
        _drawCandidates(canvas, i, cell, candidates);
      } else if (c.hasNotes) {
        _drawNotes(canvas, i, cell);
      }
    }
  }

  /// Contorno das regiões, linha da cadeia e borda das casas do raciocínio.
  void _drawHintFrames(Canvas canvas, HintMarks hint, double cell) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = tokens.accent;
    for (final unit in hint.units) {
      if (unit < 27) {
        canvas.drawRect(_unitRect(unit, cell).deflate(1.5), stroke);
        continue;
      }
      // Uma diagonal não é um retângulo: contorna casa por casa.
      for (var i = 0; i < _variant.cellCount; i++) {
        if (_variant.isOnDiagonal(unit - 27, i)) {
          canvas.drawRect(_rect(i, cell).deflate(1.5), stroke);
        }
      }
    }
    if (hint.linked) {
      // Só entre as casas: dentro delas, a linha cobriria a letra.
      canvas.save();
      for (final i in hint.pattern) {
        canvas.clipRect(_rect(i, cell).deflate(2.5), clipOp: ClipOp.difference);
      }
      canvas
        ..drawPath(
          Path()..addPolygon([
            for (final i in hint.pattern) _rect(i, cell).center,
          ], false),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round
            ..color = tokens.accent,
        )
        ..restore();
    }
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = tokens.ink;
    for (final i in hint.pattern) {
      canvas.drawRect(_rect(i, cell).deflate(2.5), border);
    }
  }

  /// Números possíveis numa casa da dica: em negrito num círculo os que
  /// sustentam o raciocínio, riscados os que saem. A letra, se houver, vem
  /// antes deles.
  void _drawCandidates(Canvas canvas, int i, double cell, List<int> numbers) {
    final marks = hint!;
    final order = marks.lettered ? marks.pattern.indexOf(i) : -1;
    final count = numbers.length + (order < 0 ? 0 : 1);
    final (side, centers) = _hintSlots(_rect(i, cell), count);
    final base = SudokuTokens.boardPencil.copyWith(
      fontFamily: fontFamily,
      fontSize: side * 0.86,
      color: tokens.ink,
    );
    final bold = base.copyWith(fontWeight: FontWeight.w700);
    if (order >= 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCircle(center: centers.first, radius: side * 0.47),
          const Radius.circular(3),
        ),
        Paint()..color = tokens.ink,
      );
      _drawText(
        canvas,
        patternLetter(order),
        bold.copyWith(color: tokens.surface),
        centers.first,
      );
    }
    for (final (k, n) in numbers.indexed) {
      final center = centers[order < 0 ? k : k + 1];
      final candidate = (cell: i, value: n);
      final isUsed = marks.used.contains(candidate);
      if (isUsed) {
        canvas.drawCircle(
          center,
          side * 0.5,
          Paint()..color = tokens.sameNumber,
        );
      }
      _drawText(canvas, '$n', isUsed ? bold : base, center);
      if (marks.crossedOut.contains(candidate)) {
        final arm = Offset(side * 0.42, -side * 0.42);
        canvas.drawLine(
          center - arm,
          center + arm,
          Paint()
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..color = tokens.error,
        );
      }
    }
  }

  /// Lado e centros de [count] marcas em fileiras centradas na célula, sem
  /// encostar na borda. Até quatro ficam maiores, em fileiras de duas.
  static (double, List<Offset>) _hintSlots(Rect rect, int count) {
    final perRow = count <= 4 ? 2 : 3;
    final side = rect.width * (count <= 4 ? 0.41 : 0.28);
    final rows = (count / perRow).ceil();
    // A fileira incompleta é a primeira.
    final first = count - (rows - 1) * perRow;
    return (
      side,
      [
        for (var r = 0; r < rows; r++)
          for (var k = 0, inRow = r == 0 ? first : perRow; k < inRow; k++)
            rect.center +
                Offset(
                  (k - (inRow - 1) / 2) * side,
                  (r - (rows - 1) / 2) * side,
                ),
      ],
    );
  }

  static double _miniSide(double cell) => (cell - 3) / 3;

  /// Centro do lugar [k] (0 a 8) da grade 3×3 de anotações da célula. A folga
  /// é para os números não encostarem nas linhas dos blocos.
  Offset _miniCenter(int i, int k, double cell) {
    final rect = _rect(i, cell).deflate(1.5);
    final mini = _miniSide(cell);
    // Com seis números são só duas fileiras, centradas.
    final top = (3 - _variant.size / 3) / 2;
    return Offset(
      rect.left + mini * (k % 3 + 0.5),
      rect.top + mini * (top + k ~/ 3 + 0.5),
    );
  }

  /// Cor de fundo da célula [i], ou `null` se ela não tem destaque.
  @visibleForTesting
  Color? backgroundFor(int i) {
    if (i == selected) return tokens.selectedCell;
    if (hint?.pattern.contains(i) ?? false) return tokens.accentSoft;
    if (conflicts.contains(i)) return tokens.conflict;
    final value = session.board[i].value;
    final hl = highlightNumber;
    if (hl != null && value == hl) return tokens.sameNumber;
    final sel = selected;
    if (highlightUnits && sel != null && _variant.sharesUnit(sel, i)) {
      return tokens.highlight;
    }
    return null;
  }

  void _drawGrid(Canvas canvas, Size size, double cell) {
    final thin = Paint()
      ..color = tokens.gridLine
      ..strokeWidth = _scaled(thinLine, cell);
    final thick = Paint()
      ..color = tokens.ink
      ..strokeWidth = _scaled(thickLine, cell);
    final Variant(size: n, :boxRows, :boxCols) = _variant;
    // As grossas por cima das finas.
    for (final (paint, isBox) in [(thin, false), (thick, true)]) {
      for (var k = 1; k < n; k++) {
        final p = k * cell;
        if ((k % boxCols == 0) == isBox) {
          canvas.drawLine(Offset(p, 0), Offset(p, size.height), paint);
        }
        if ((k % boxRows == 0) == isBox) {
          canvas.drawLine(Offset(0, p), Offset(size.width, p), paint);
        }
      }
    }
    canvas.drawRect(
      (Offset.zero & size).deflate(_scaled(thickLine, cell) / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _scaled(thickLine, cell)
        ..color = tokens.ink,
    );
  }

  /// Um traço por diagonal: elas não dependem da cor. Onde há número ou
  /// anotação, o traço só aparece nos cantos da casa.
  void _drawDiagonals(Canvas canvas, Size size, double cell) {
    canvas.save();
    for (var i = 0; i < _variant.cellCount; i++) {
      if (!_variant.isOnAnyDiagonal(i)) continue;
      final c = session.board[i];
      final marked = hint?.candidates.containsKey(i) ?? false;
      if (c.isEmpty && !c.hasNotes && !marked) continue;
      canvas.clipRect(
        _rect(i, cell).deflate(cell * 0.16),
        clipOp: ClipOp.difference,
      );
    }
    final line = Paint()
      ..color = tokens.gridLine
      ..strokeWidth = _scaled(2, cell);
    canvas
      ..drawLine(Offset.zero, size.bottomRight(Offset.zero), line)
      ..drawLine(size.topRight(Offset.zero), size.bottomLeft(Offset.zero), line)
      ..restore();
  }

  /// No 6×6 as casas são maiores, e os números também.
  double _fontSize(double largest, double wanted) =>
      math.min(largest * 9 / _variant.size, wanted);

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
      fontSize: _fontSize(28, cell * 0.66),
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
    final mini = _miniSide(cell);
    final onSelected = i == selected;
    final base = SudokuTokens.boardPencil.copyWith(
      fontFamily: fontFamily,
      fontSize: _fontSize(13, cell * 0.3),
      color: onSelected ? tokens.onSelectedCell : tokens.inkMuted,
    );
    for (final n in session.board[i].noteList) {
      final center = _miniCenter(i, n - 1, cell);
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

  /// Retângulo da linha, da coluna ou do bloco [unit].
  Rect _unitRect(int unit, double cell) {
    final n = unit % 9;
    final Variant(:size, :boxRows, :boxCols) = _variant;
    final across = size ~/ boxCols;
    return switch (unit ~/ 9) {
      0 => Rect.fromLTWH(0, n * cell, size * cell, cell),
      1 => Rect.fromLTWH(n * cell, 0, cell, size * cell),
      _ => Rect.fromLTWH(
        n % across * boxCols * cell,
        n ~/ across * boxRows * cell,
        boxCols * cell,
        boxRows * cell,
      ),
    };
  }

  Rect _rect(int i, double cell) => Rect.fromLTWH(
    _variant.colOf(i) * cell,
    _variant.rowOf(i) * cell,
    cell,
    cell,
  );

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
      oldDelegate.hint != hint ||
      oldDelegate.enterCell != enterCell ||
      oldDelegate.enterScale != enterScale ||
      oldDelegate.selectScale != selectScale ||
      oldDelegate.pulseCell != pulseCell ||
      oldDelegate.pulse != pulse;
}
