import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';

/// Técnicas cujas células o texto cita por letra (A, B, C…), na ordem de
/// `HintStep.pattern`.
const Set<HintTechnique> letteredTechniques = {
  HintTechnique.skyscraper,
  HintTechnique.twoStringKite,
  HintTechnique.xyWing,
  HintTechnique.xyzWing,
  HintTechnique.wWing,
  HintTechnique.xyChain,
};

/// Técnicas em que ver os outros números iguais no tabuleiro explica o passo.
const Set<HintTechnique> sameNumberTechniques = {
  HintTechnique.hiddenSingleBox,
  HintTechnique.hiddenSingleLine,
};

/// Letra da célula na posição [index] do padrão.
String patternLetter(int index) => String.fromCharCode(0x41 + index);

/// Onde olhar, sem dizer o número: "Olhe o bloco 4 (meio, à esquerda). Um
/// número que falta…". Só aqui o bloco vem com a posição.
String hintLookText(
  AppLocalizations l,
  HintStep step, [
  Variant variant = Variant.classic,
]) =>
    '${l.hintLook(_units(l, step.units, l.unitThe, placedIn: variant))} '
    '${l.hintTeaser(step.technique.name)}';

/// Por que o passo funciona. [candidates] são os números possíveis antes dele
/// (`LogicHint.candidatesAt`); [isFirst] diz se não há passos anteriores.
String hintWhyText(
  AppLocalizations l,
  HintStep step,
  Map<int, List<int>> candidates, {
  required bool isFirst,
  Variant variant = Variant.classic,
}) {
  // As unidades que uma casa divide com outra.
  final shares = variant.diagonals ? l.unitsDiagonal : l.unitsClassic;
  final p = step.pattern;
  List<int> of(int k) => candidates[p[k]]!;
  int other(int k, int than) => of(k).firstWhere((v) => v != than);
  final n = step.used.first.value;
  final after = isFirst ? 'no' : 'yes';
  final where = _units(l, step.units, l.unitOf);
  final distinct = {for (final c in step.used) c.value}.toList()..sort();

  switch (step.technique) {
    case HintTechnique.hiddenSingleBox || HintTechnique.hiddenSingleLine:
      return l.hintWhyHiddenSingle(
        n,
        where,
        cellName(l, p.first, variant),
        after,
        shares,
      );
    case HintTechnique.nakedSingle:
      return l.hintWhyNakedSingle(
        cellName(l, p.first, variant),
        n,
        after,
        shares,
      );
    case HintTechnique.pointing || HintTechnique.claiming:
      final shared = [_sharedUnit(p, variant, except: step.units.first)];
      return l.hintWhyLocked(
        n,
        where,
        _units(l, shared, l.unitIn),
        _units(l, shared, l.unitOf),
      );
    case HintTechnique.nakedPair || HintTechnique.nakedTriple:
      return l.hintWhyNakedSet(
        p.length,
        _join([for (final v in distinct) '$v'], l.listOr),
        where,
      );
    case HintTechnique.hiddenPair || HintTechnique.hiddenTriple:
      return l.hintWhyHiddenSet(p.length, joinNumbers(l, distinct), where);
    case HintTechnique.xWing || HintTechnique.swordfish:
      final byRow = step.units.first < 9;
      final cross = {
        for (final i in p)
          if (byRow) 9 + variant.colOf(i) else variant.rowOf(i),
      }.toList();
      return l.hintWhyFish(
        n,
        where,
        _units(l, cross, l.unitIn),
        _units(l, cross, l.unitOf),
        byRow ? 'rows' : 'columns',
      );
    case HintTechnique.skyscraper || HintTechnique.twoStringKite:
      return l.hintWhyTwoLinks(
        n,
        _units(l, [step.units[0]], l.unitIn),
        _units(l, [step.units[1]], l.unitIn),
        _units(l, [
          _sharedUnit([p[1], p[2]], variant),
        ], l.unitIn),
        shares,
      );
    case HintTechnique.xyWing || HintTechnique.xyzWing:
      final z = step.eliminated.first.value;
      final (a, b) = (other(1, z), other(2, z));
      return step.technique == HintTechnique.xyWing
          ? l.hintWhyXyWing(a, b, z, shares)
          : l.hintWhyXyzWing(a, b, z, shares);
    case HintTechnique.wWing:
      final y = step.eliminated.first.value;
      return l.hintWhyWWing(other(0, y), y, where, shares);
    case HintTechnique.uniqueRectangle:
      return l.hintWhyUniqueRectangle(distinct[0], distinct[1]);
    case HintTechnique.xyChain:
      final z = step.eliminated.first.value;
      final links = <String>[];
      var last = z;
      for (var k = 0; k < p.length; k++) {
        last = other(k, last);
        // Espaços fixos: a igualdade não quebra no fim da linha.
        links.add('${patternLetter(k)}\u00a0=\u00a0$last');
      }
      return l.hintWhyXyChain(
        z,
        links.join(', '),
        patternLetter(p.length - 1),
        shares,
      );
    case HintTechnique.contradiction:
      return l.hintWhyContradiction(cellName(l, p.first, variant), n);
  }
}

/// O que só se vê no tabuleiro, para o leitor de tela: a posição das letras e
/// os números riscados.
String hintBoardText(
  AppLocalizations l,
  HintStep step, [
  Variant variant = Variant.classic,
]) => [
  if (letteredTechniques.contains(step.technique))
    l.hintLegend(
      [
        for (final (k, i) in step.pattern.indexed)
          '${patternLetter(k)}, ${cellName(l, i, variant)}',
      ].join('; '),
    ),
  if (step.eliminated.isNotEmpty)
    l.hintCrossedOut(
      [
        for (final i in {for (final c in step.eliminated) c.cell})
          l.hintNumberAt(
            joinNumbers(l, [
              for (final c in step.eliminated)
                if (c.cell == i) c.value,
            ]),
            cellName(l, i, variant),
          ),
      ].join('; '),
    ),
].join(' ');

/// "linha 2, coluna 5".
String cellName(
  AppLocalizations l,
  int i, [
  Variant variant = Variant.classic,
]) => l.hintCell(variant.rowOf(i) + 1, variant.colOf(i) + 1);

/// Linha, coluna, bloco ou diagonal que contém todas as [cells].
int _sharedUnit(List<int> cells, Variant variant, {int? except}) {
  for (final (base, of) in [
    (0, variant.rowOf),
    (9, variant.colOf),
    (18, variant.boxOf),
  ]) {
    final unit = base + of(cells.first);
    if (unit != except && cells.every((i) => base + of(i) == unit)) return unit;
  }
  for (var d = 0; d < 2; d++) {
    if (27 + d != except && cells.every((i) => variant.isOnDiagonal(d, i))) {
      return 27 + d;
    }
  }
  throw ArgumentError.value(cells, 'cells', 'sem unidade em comum');
}

/// "a linha 2", "as linhas 2 e 7", "a linha 2 e a coluna 5", conforme [form].
/// Com [placedIn], o bloco vem com a posição naquele tabuleiro.
String _units(
  AppLocalizations l,
  List<int> units,
  String Function(String kind, String n) form, {
  Variant? placedIn,
}) {
  const kinds = ['row', 'column', 'box'];
  const plurals = ['rows', 'columns', 'boxes'];
  final parts = [
    for (var k = 0; k < 3; k++)
      if ({
            for (final u in units)
              if (u ~/ 9 == k) u % 9 + 1,
          }.toList()
          case final list when list.isNotEmpty)
        form(
          list.length == 1 ? kinds[k] : plurals[k],
          _join([
            for (final n in list..sort())
              if (k == 2 && placedIn != null)
                l.hintBoxAt(n, placedIn == Variant.mini ? 'm$n' : 'b$n')
              else
                '$n',
          ], l.listAnd),
        ),
    // As diagonais têm nome, não número.
    if (units.contains(27)) form('down', ''),
    if (units.contains(28)) form('up', ''),
  ];
  return _join(parts, l.listAnd);
}

/// "2", "2 e 7", "2, 5 e 7".
String joinNumbers(AppLocalizations l, List<int> numbers) =>
    _join([for (final n in numbers) '$n'], l.listAnd);

String _join(
  List<String> parts,
  String Function(String first, String last) last,
) => parts.length == 1
    ? parts.single
    : last(parts.sublist(0, parts.length - 1).join(', '), parts.last);
