import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:sudoku_engine/src/grid.dart' show bitCount, bitOf, lowestValue;
import 'package:sudoku_engine/src/variant.dart';

/// Técnicas de resolução humana, da mais simples à mais difícil, com a nota
/// de cada uma numa escala parecida com a do Sudoku Explainer.
///
/// A nota de um puzzle é a da técnica mais difícil que ele exige quando o
/// jogador usa sempre a mais simples disponível.
enum Technique {
  /// O número só cabe numa célula do bloco.
  hiddenSingleBox(1.2),

  /// O número só cabe numa célula da linha ou da coluna.
  hiddenSingleLine(1.5),

  /// A célula só tem um candidato.
  nakedSingle(2.3),

  /// Num bloco, o número só cabe numa linha ou coluna: sai do resto dela.
  pointing(2.6),

  /// Numa linha ou coluna, o número só cabe num bloco: sai do resto dele.
  claiming(2.8),

  /// Duas células da unidade com os mesmos dois candidatos.
  nakedPair(3),

  /// Peixe de tamanho 2.
  xWing(3.2),

  /// Dois números que só cabem nas mesmas duas células da unidade.
  hiddenPair(3.4),

  /// Três células da unidade com três candidatos no total.
  nakedTriple(3.6),

  /// Peixe de tamanho 3.
  swordfish(3.8),

  /// Três números que só cabem nas mesmas três células da unidade.
  hiddenTriple(4),

  /// Duas linhas (ou colunas) com o número em só duas células, alinhadas
  /// numa ponta: o número sai de quem vê as duas outras pontas.
  skyscraper(4),

  /// Uma linha e uma coluna com o número em só duas células, ligadas por um
  /// bloco: o número sai de quem vê as duas outras pontas.
  twoStringKite(4.1),

  /// Pivô {a,b} com pinças {a,c} e {b,c}: c sai de quem vê as duas pinças.
  xyWing(4.2),

  /// Pivô {a,b,c} com pinças {a,c} e {b,c}: c sai de quem vê os três.
  xyzWing(4.4),

  /// Duas células iguais {a,b} que não se veem, ligadas por um par conjugado
  /// de a: b sai de quem vê as duas.
  wWing(4.5),

  /// Quatro células em duas linhas, duas colunas e dois blocos, três delas só
  /// com {a,b}: se a quarta também ficasse com a ou b, daria para trocar os
  /// dois e haveria duas soluções. A quarta perde a e b (tipo 1).
  ///
  /// Só vale em tabuleiros de solução única, como os do gerador.
  uniqueRectangle(4.6),

  /// Cadeia de células com dois candidatos, cada uma dividindo um número com a
  /// seguinte: uma das pontas tem o número z, que sai de quem vê as duas.
  xyChain(6),

  /// Supor um dos dois candidatos de uma célula leva, só com singles, a um
  /// absurdo: o candidato sai. É tentativa e erro de um nível.
  contradiction(7);

  new(this.score);

  /// Nota da técnica.
  final double score;
}

/// Avaliação de um puzzle.
@immutable
final class Rating {
  /// Cria uma avaliação.
  const new({
    required this.score,
    required this.hardest,
    required this.isSolved,
    required this.steps,
  });

  /// Nota de um puzzle que as técnicas conhecidas não resolvem.
  static const unsolvedScore = 10.0;

  /// Nota do puzzle: a da técnica mais difícil usada, ou [unsolvedScore] se
  /// as técnicas conhecidas não bastarem (ou o tabuleiro for inválido).
  final double score;

  /// Técnica mais difícil usada, ou `null` se nenhuma foi necessária.
  final Technique? hardest;

  /// As técnicas conhecidas resolveram o puzzle até o fim.
  final bool isSolved;

  /// Quantas vezes cada técnica foi usada.
  final Map<Technique, int> steps;

  /// Quantos passos usaram técnicas de nota [score] ou maior.
  int stepsFrom(double score) => steps.entries
      .where((e) => e.key.score >= score)
      .fold(0, (n, e) => n + e.value);

  @override
  String toString() =>
      'Rating(${score.toStringAsFixed(1)}, ${hardest?.name}, '
      '${isSolved ? 'resolvido' : 'travado'})';
}

/// Próximo passo de quem resolve o tabuleiro com a técnica mais simples.
@immutable
final class NextStep {
  /// Cria um passo.
  const new({
    required this.technique,
    required this.unit,
    required this.cell,
    required this.value,
  });

  /// Primeira técnica a aplicar.
  final Technique technique;

  /// Onde olhar, no tabuleiro 9×9: 0 a 8 são as linhas, 9 a 17 as colunas, 18
  /// a 26 os blocos e 27 e 28 as diagonais. No 6×6, seis de cada.
  /// Em técnicas espalhadas pelo tabuleiro, é uma das unidades envolvidas.
  final int unit;

  /// Primeira célula que se resolve a partir de [technique]. Se ela só tira
  /// candidatos, pode haver outros passos no meio.
  final int cell;

  /// Número de [cell].
  final int value;
}

/// Um candidato: um número numa célula.
typedef Candidate = ({int cell, int value});

/// Um passo lógico completo, com o que é preciso para explicá-lo.
@immutable
final class LogicStep {
  /// Cria um passo.
  const new({
    required this.technique,
    required this.units,
    required this.pattern,
    required this.used,
    required this.eliminated,
    this.placement,
  });

  /// Técnica aplicada.
  final Technique technique;

  /// Onde olhar, como em [NextStep.unit]; a principal vem primeiro.
  final List<int> units;

  /// Células que formam o padrão. Numa cadeia, na ordem dela.
  final List<int> pattern;

  /// Candidatos em que o raciocínio se apoia, todos em `pattern`. Na
  /// contradição, é a hipótese testada.
  final List<Candidate> used;

  /// Candidatos que saem. Vazio quando o passo coloca um número.
  final List<Candidate> eliminated;

  /// Número colocado, ou `null` se o passo só elimina candidatos.
  final Candidate? placement;

  @override
  String toString() =>
      '${technique.name} em $units: padrão $pattern, usa $used, '
      '${placement == null ? 'tira $eliminated' : 'coloca $placement'}';
}

/// Avalia a dificuldade de um puzzle resolvendo-o como uma pessoa.
///
/// Em cada passo aplica a técnica mais simples que faz progresso (coloca um
/// número ou elimina um candidato) e recomeça. Tabuleiros com conflito ou sem
/// solução recebem [Rating.unsolvedScore] e `isSolved == false`.
///
/// Supõe que a solução é única, e não confere: quem garante isso é o `Solver`.
class Rater {
  /// Cria um avaliador sem estado, para tabuleiros de [variant].
  const new({this.variant = Variant.classic});

  /// Regras dos tabuleiros.
  final Variant variant;

  /// Avalia [cells]. Com [upTo], só usa técnicas até essa (inclusive).
  Rating rate(List<int> cells, {Technique upTo = Technique.contradiction}) =>
      _rate(cells, upTo, null);

  /// Até onde dá para preencher [cells] sem as técnicas [except] e sem
  /// contradição: os números do tabuleiro quando nada mais avança.
  ///
  /// `null` se as pistas tiverem conflito ou se esse raciocínio chegar a um
  /// absurdo.
  List<int>? fillWithout(List<int> cells, Set<Technique> except) {
    variant.layout.checkShape(cells);
    final state = _State.fromGivens(cells, variant.layout);
    if (state == null) return null;
    final allowed = [
      for (final t in Technique.values)
        if (t != Technique.contradiction && !except.contains(t)) t,
    ];
    while (!state.isSolved) {
      if (state.isBroken) return null;
      if (!allowed.any(state.apply)) break;
    }
    return List.unmodifiable(state.values);
  }

  /// Como [rate], mas confere depois de cada passo que nenhuma técnica tirou
  /// de uma célula o valor de [solution]. Lança [StateError] se tirar.
  @visibleForTesting
  Rating rateChecked(List<int> cells, List<int> solution) =>
      _rate(cells, Technique.contradiction, solution);

  Rating _rate(List<int> cells, Technique upTo, List<int>? solution) {
    variant.layout.checkShape(cells);
    final state = _State.fromGivens(cells, variant.layout);
    final steps = <Technique, int>{};
    if (state == null) return _stuck(steps, null);
    Technique? hardest;
    while (!state.isSolved) {
      if (state.isBroken) return _stuck(steps, hardest);
      Technique? used;
      for (final t in Technique.values) {
        if (t.index > upTo.index) break;
        if (state.apply(t)) {
          used = t;
          break;
        }
      }
      if (used == null) return _stuck(steps, hardest);
      if (solution != null) state.checkAgainst(solution, used);
      steps[used] = (steps[used] ?? 0) + 1;
      if (hardest == null || used.index > hardest.index) hardest = used;
    }
    return Rating(
      score: hardest?.score ?? 0,
      hardest: hardest,
      isSolved: true,
      steps: Map.unmodifiable(steps),
    );
  }

  /// Próximo passo a partir de [cells], ou `null` se o tabuleiro estiver
  /// completo, tiver conflito ou as técnicas conhecidas não bastarem.
  NextStep? nextStep(List<int> cells) {
    variant.layout.checkShape(cells);
    final state = _State.fromGivens(cells, variant.layout);
    if (state == null) return null;
    Technique? first;
    var unit = -1;
    while (!state.isSolved && !state.isBroken) {
      Technique? used;
      for (final t in Technique.values) {
        if (state.apply(t)) {
          used = t;
          break;
        }
      }
      if (used == null) return null;
      if (first == null) {
        first = used;
        unit = state.lastUnit;
      }
      final cell = state.lastPlaced;
      if (cell >= 0) {
        return NextStep(
          technique: first,
          unit: unit,
          cell: cell,
          value: state.values[cell],
        );
      }
    }
    return null;
  }

  /// Passos que levam de [cells] ao próximo número: eliminações, se forem
  /// necessárias, e por fim um passo com [LogicStep.placement]. `null` nos
  /// mesmos casos de [nextStep].
  ///
  /// O avaliador também faz eliminações que não ajudam a chegar àquele número;
  /// elas ficam de fora.
  List<LogicStep>? explain(List<int> cells) {
    variant.layout.checkShape(cells);
    final state = _State.fromGivens(cells, variant.layout)?..recording = true;
    if (state == null) return null;
    final steps = <LogicStep>[];
    final needs = <List<Candidate>?>[];
    // Passo que tirou cada candidato. O que falta aqui já não cabia de início.
    final removedBy = <Candidate, int>{};
    while (!state.isSolved && !state.isBroken) {
      Technique? used;
      for (final t in Technique.values) {
        if (state.apply(t)) {
          used = t;
          break;
        }
      }
      if (used == null) return null;
      for (final c in state.eliminated) {
        removedBy[c] = steps.length;
      }
      steps.add(state.describe(used));
      needs.add(state.needs);
      if (state.lastPlaced >= 0) return _relevant(steps, needs, removedBy);
    }
    return null;
  }

  /// Só os passos de que o último depende, direta ou indiretamente.
  static List<LogicStep> _relevant(
    List<LogicStep> steps,
    List<List<Candidate>?> needs,
    Map<Candidate, int> removedBy,
  ) {
    final keep = {steps.length - 1};
    for (var i = steps.length - 1; i >= 0; i--) {
      if (!keep.contains(i)) continue;
      final absent = needs[i];
      if (absent == null) {
        keep.addAll([for (var j = 0; j < i; j++) j]);
        break;
      }
      for (final c in absent) {
        final by = removedBy[c];
        if (by != null && by < i) keep.add(by);
      }
    }
    return List.unmodifiable([
      for (var i = 0; i < steps.length; i++)
        if (keep.contains(i)) steps[i],
    ]);
  }

  /// Aplica só a técnica [t] a um estado montado à mão: [values] são os 81
  /// números e [candidates], as máscaras das células vazias. `null` se ela não
  /// avança.
  @visibleForTesting
  LogicStep? tryTechnique(List<int> values, List<int> candidates, Technique t) {
    final state = _State._(
      variant.layout,
      Uint8List.fromList(values),
      Uint16List.fromList(candidates),
    )..recording = true;
    return state.apply(t) ? state.describe(t) : null;
  }

  /// Indica se [cells] pode ser resolvido apenas com singles. Tabuleiros com
  /// conflito devolvem `false`.
  bool solvableWithSingles(List<int> cells) =>
      rate(cells, upTo: Technique.nakedSingle).isSolved;

  static Rating _stuck(Map<Technique, int> steps, Technique? hardest) => Rating(
    score: Rating.unsolvedScore,
    hardest: hardest,
    isSolved: false,
    steps: Map.unmodifiable(steps),
  );
}

/// Números e candidatos durante a resolução.
final class _State {
  new _(this._g, this.values, this.cand);

  final Layout _g;

  // Atalhos: as técnicas leem a geometria pelo nome.
  late final int size = _g.size;
  late final int cellCount = _g.cellCount;
  late final int allCandidates = _g.all;
  late final Uint8List rowOf = _g.rowOf;
  late final Uint8List colOf = _g.colOf;
  late final Uint8List boxOf = _g.boxOf;
  late final List<List<int>> units = _g.units;
  late final List<Uint8List> _peers = _g.peers;

  /// Índice em [units] do primeiro bloco e o do fim deles.
  late final int _firstBox = 2 * size;
  late final int _endBox = 3 * size;

  bool _sees(int a, int b) => _g.sees(a, b);

  /// Estado inicial, ou `null` se as pistas tiverem conflito.
  static _State? fromGivens(List<int> cells, Layout g) {
    final s = _State._(g, Uint8List(g.cellCount), Uint16List(g.cellCount))
      ..cand.fillRange(0, g.cellCount, g.all);
    for (var i = 0; i < g.cellCount; i++) {
      final v = cells[i];
      if (v == 0) continue;
      if (v < 1 || v > g.size || s.cand[i] & bitOf(v) == 0) return null;
      s.place(i, v);
    }
    return s;
  }

  final Uint8List values;
  final Uint16List cand;

  /// Unidade em que a última técnica foi aplicada (índice em [units]).
  int lastUnit = -1;

  /// Célula preenchida pela última técnica, ou -1 se ela só tirou candidatos.
  int lastPlaced = -1;

  /// Guarda os detalhes de cada passo. Só para explicar: a geração avalia
  /// milhares de tabuleiros e não precisa deles.
  bool recording = false;
  List<int> _units = const [];
  List<int> _pattern = const [];
  List<Candidate> _used = const [];

  /// Candidatos que a última técnica tirou.
  final List<Candidate> eliminated = [];

  /// Candidatos cuja ausência a última técnica exige. `null`: depende de tudo.
  List<Candidate>? needs = const [];

  LogicStep describe(Technique t) => LogicStep(
    technique: t,
    units: List.unmodifiable(_units),
    pattern: List.unmodifiable(_pattern),
    used: List.unmodifiable(_used),
    eliminated: List.unmodifiable(eliminated),
    placement: lastPlaced < 0
        ? null
        : (cell: lastPlaced, value: values[lastPlaced]),
  );

  /// Registra o passo. [naked] são as células cujo conjunto de candidatos
  /// importa; [links], os números cujas posições numa unidade importam.
  void _record({
    required List<int> units,
    required List<int> pattern,
    required List<Candidate> used,
    List<int> naked = const [],
    List<({int unit, int bit})> links = const [],
  }) {
    _units = units;
    _pattern = pattern;
    _used = used;
    needs = [
      for (final i in naked)
        for (var v = 1; v <= size; v++)
          if (cand[i] & bitOf(v) == 0) (cell: i, value: v),
      for (final (:unit, :bit) in links)
        for (final i in this.units[unit])
          if (values[i] == 0 && cand[i] & bit == 0)
            (cell: i, value: lowestValue(bit)),
    ];
  }

  /// Todos os candidatos de [mask] nas células [cells].
  List<Candidate> _all(Iterable<int> cells, [int mask = -1]) => [
    for (final i in cells)
      for (var v = 1; v <= size; v++)
        if (cand[i] & mask & bitOf(v) != 0) (cell: i, value: v),
  ];

  _State clone() =>
      _State._(_g, Uint8List.fromList(values), Uint16List.fromList(cand));

  bool get isSolved => !values.contains(0);

  void checkAgainst(List<int> solution, Technique used) {
    for (var i = 0; i < cellCount; i++) {
      final ok = values[i] == 0
          ? cand[i] & bitOf(solution[i]) != 0
          : values[i] == solution[i];
      if (!ok) throw StateError('${used.name} errou na célula $i');
    }
  }

  /// Alguma célula vazia ficou sem candidatos, ou algum número não cabe
  /// mais em lugar nenhum de uma unidade.
  bool get isBroken {
    for (var i = 0; i < cellCount; i++) {
      if (values[i] == 0 && cand[i] == 0) return true;
    }
    for (final unit in units) {
      var seen = 0;
      for (final i in unit) {
        seen |= values[i] == 0 ? cand[i] : bitOf(values[i]);
      }
      if (seen != allCandidates) return true;
    }
    return false;
  }

  void place(int i, int v) {
    values[i] = v;
    cand[i] = 0;
    final keep = ~bitOf(v);
    for (final p in _peers[i]) {
      cand[p] &= keep;
    }
  }

  /// Tira [mask] dos candidatos de [i]. Devolve se mudou algo.
  bool eliminate(int i, int mask) {
    if (values[i] != 0 || cand[i] & mask == 0) return false;
    if (recording) eliminated.addAll(_all([i], mask));
    cand[i] &= ~mask;
    return true;
  }

  bool apply(Technique t) {
    lastPlaced = -1;
    eliminated.clear();
    return _apply(t);
  }

  bool _apply(Technique t) => switch (t) {
    Technique.hiddenSingleBox => _hiddenSingle(_firstBox, _endBox),
    Technique.hiddenSingleLine =>
      _hiddenSingle(0, _firstBox) || _hiddenSingle(_endBox, units.length),
    Technique.nakedSingle => _nakedSingle(),
    Technique.pointing => _pointing(),
    Technique.claiming => _claiming(),
    Technique.nakedPair => _nakedSubset(2),
    Technique.xWing => _fish(2),
    Technique.hiddenPair => _hiddenSubset(2),
    Technique.nakedTriple => _nakedSubset(3),
    Technique.swordfish => _fish(3),
    Technique.hiddenTriple => _hiddenSubset(3),
    Technique.skyscraper => _skyscraper(),
    Technique.twoStringKite => _twoStringKite(),
    Technique.xyWing => _xyWing(),
    Technique.xyzWing => _xyzWing(),
    Technique.wWing => _wWing(),
    Technique.uniqueRectangle => _uniqueRectangle(),
    Technique.xyChain => _xyChain(),
    Technique.contradiction => _contradiction(),
  };

  bool _hiddenSingle(int fromUnit, int toUnit) {
    for (var u = fromUnit; u < toUnit; u++) {
      final unit = units[u];
      for (var v = 1; v <= size; v++) {
        final bit = bitOf(v);
        var where = -1;
        var hits = 0;
        for (final i in unit) {
          if (values[i] == v) {
            hits = -1;
            break;
          }
          if (cand[i] & bit != 0) {
            where = i;
            if (++hits > 1) break;
          }
        }
        if (hits == 1) {
          if (recording) {
            _record(
              units: [u],
              pattern: [where],
              used: [(cell: where, value: v)],
              links: [(unit: u, bit: bit)],
            );
          }
          place(where, v);
          lastUnit = u;
          lastPlaced = where;
          return true;
        }
      }
    }
    return false;
  }

  bool _nakedSingle() {
    for (var i = 0; i < cellCount; i++) {
      if (values[i] == 0 && bitCount[cand[i]] == 1) {
        if (recording) {
          _record(
            units: [_firstBox + boxOf[i]],
            pattern: [i],
            used: _all([i]),
            naked: [i],
          );
        }
        place(i, lowestValue(cand[i]));
        lastUnit = _firstBox + boxOf[i];
        lastPlaced = i;
        return true;
      }
    }
    return false;
  }

  /// Células vazias de [unit] que têm o candidato [bit].
  List<int> _spots(List<int> unit, int bit) => [
    for (final i in unit)
      if (values[i] == 0 && cand[i] & bit != 0) i,
  ];

  bool _pointing() {
    for (var b = _firstBox; b < _endBox; b++) {
      for (var v = 1; v <= size; v++) {
        final bit = bitOf(v);
        final spots = _spots(units[b], bit);
        if (spots.length < 2) continue;
        final row = rowOf[spots.first];
        final col = colOf[spots.first];
        var changed = false;
        if (spots.every((i) => rowOf[i] == row)) {
          for (final i in units[row]) {
            if (boxOf[i] != b - _firstBox) changed |= eliminate(i, bit);
          }
        } else if (spots.every((i) => colOf[i] == col)) {
          for (final i in units[size + col]) {
            if (boxOf[i] != b - _firstBox) changed |= eliminate(i, bit);
          }
        }
        // Num bloco, as casas também podem estar todas numa diagonal.
        for (var d = _endBox; d < units.length && !changed; d++) {
          if (!spots.every(units[d].contains)) continue;
          for (final i in units[d]) {
            if (boxOf[i] != b - _firstBox) changed |= eliminate(i, bit);
          }
        }
        if (changed) {
          if (recording) {
            _record(
              units: [b],
              pattern: spots,
              used: _all(spots, bit),
              links: [(unit: b, bit: bit)],
            );
          }
          lastUnit = b;
          return true;
        }
      }
    }
    return false;
  }

  bool _claiming() {
    for (var u = 0; u < units.length; u++) {
      if (u >= _firstBox && u < _endBox) continue;
      for (var v = 1; v <= size; v++) {
        final bit = bitOf(v);
        final spots = _spots(units[u], bit);
        if (spots.length < 2) continue;
        final box = boxOf[spots.first];
        if (!spots.every((i) => boxOf[i] == box)) continue;
        var changed = false;
        for (final i in units[_firstBox + box]) {
          if (!units[u].contains(i)) changed |= eliminate(i, bit);
        }
        if (changed) {
          if (recording) {
            _record(
              units: [u],
              pattern: spots,
              used: _all(spots, bit),
              links: [(unit: u, bit: bit)],
            );
          }
          lastUnit = u;
          return true;
        }
      }
    }
    return false;
  }

  bool _nakedSubset(int k) {
    for (var u = 0; u < units.length; u++) {
      final unit = units[u];
      final open = [
        for (final i in unit)
          if (values[i] == 0 && bitCount[cand[i]] <= k) i,
      ];
      if (open.length < k) continue;
      for (final combo in _combinations(open, k)) {
        var union = 0;
        for (final i in combo) {
          union |= cand[i];
        }
        if (bitCount[union] != k) continue;
        var changed = false;
        for (final i in unit) {
          if (!combo.contains(i)) changed |= eliminate(i, union);
        }
        if (changed) {
          if (recording) {
            _record(
              units: [u],
              pattern: combo,
              used: _all(combo),
              naked: combo,
            );
          }
          lastUnit = u;
          return true;
        }
      }
    }
    return false;
  }

  bool _hiddenSubset(int k) {
    for (var u = 0; u < units.length; u++) {
      final unit = units[u];
      final placed = unit.fold(
        0,
        (m, i) => values[i] == 0 ? m : m | bitOf(values[i]),
      );
      final digits = [
        for (var v = 1; v <= size; v++)
          if (placed & bitOf(v) == 0 && _spots(unit, bitOf(v)).length <= k) v,
      ];
      if (digits.length < k) continue;
      for (final combo in _combinations(digits, k)) {
        var mask = 0;
        final cells = <int>{};
        for (final v in combo) {
          mask |= bitOf(v);
          cells.addAll(_spots(unit, bitOf(v)));
        }
        if (cells.length != k) continue;
        var changed = false;
        for (final i in cells) {
          changed |= eliminate(i, ~mask & allCandidates);
        }
        if (changed) {
          if (recording) {
            _record(
              units: [u],
              pattern: [...cells]..sort(),
              used: _all([...cells]..sort()),
              links: [for (final v in combo) (unit: u, bit: bitOf(v))],
            );
          }
          lastUnit = u;
          return true;
        }
      }
    }
    return false;
  }

  /// X-Wing (k = 2) e Swordfish (k = 3), com linhas e com colunas como base.
  bool _fish(int k) {
    for (var v = 1; v <= size; v++) {
      final bit = bitOf(v);
      for (final byRow in [true, false]) {
        // Posições (máscara de 9 bits) do número em cada linha (ou coluna).
        final base = <int>[];
        final cover = <int>[];
        for (var line = 0; line < size; line++) {
          var positions = 0;
          for (final i in units[byRow ? line : size + line]) {
            if (values[i] == 0 && cand[i] & bit != 0) {
              positions |= 1 << (byRow ? colOf[i] : rowOf[i]);
            }
          }
          final n = bitCount[positions];
          if (n >= 2 && n <= k) {
            base.add(line);
            cover.add(positions);
          }
        }
        if (base.length < k) continue;
        for (final combo in _combinations(
          List<int>.generate(base.length, (j) => j),
          k,
        )) {
          var union = 0;
          for (final j in combo) {
            union |= cover[j];
          }
          if (bitCount[union] != k) continue;
          final lines = {for (final j in combo) base[j]};
          var changed = false;
          for (var other = 0; other < size; other++) {
            if (union & (1 << other) == 0) continue;
            for (final i in units[byRow ? size + other : other]) {
              final line = byRow ? rowOf[i] : colOf[i];
              if (!lines.contains(line)) changed |= eliminate(i, bit);
            }
          }
          if (changed) {
            if (recording) {
              final base = [
                for (final n in lines)
                  if (byRow) n else size + n,
              ];
              final spots = [for (final u in base) ..._spots(units[u], bit)];
              _record(
                units: base,
                pattern: spots,
                used: _all(spots, bit),
                links: [for (final u in base) (unit: u, bit: bit)],
              );
            }
            lastUnit = byRow ? lines.first : size + lines.first;
            return true;
          }
        }
      }
    }
    return false;
  }

  /// Pares conjugados do número [bit]: unidades (de [fromUnit] até
  /// [toUnit]) em que ele cabe em exatamente duas células.
  List<List<int>> _conjugates(int bit, int fromUnit, int toUnit) => [
    for (var u = fromUnit; u < toUnit; u++)
      if (_spots(units[u], bit) case final spots when spots.length == 2) spots,
  ];

  /// Tira [bit] das células que veem [a] e [b] ao mesmo tempo.
  bool _eliminateSeenByBoth(int a, int b, int bit) {
    var changed = false;
    for (var i = 0; i < cellCount; i++) {
      if (i != a && i != b && _sees(i, a) && _sees(i, b)) {
        changed |= eliminate(i, bit);
      }
    }
    return changed;
  }

  bool _skyscraper() {
    for (var v = 1; v <= size; v++) {
      final bit = bitOf(v);
      for (final byRow in [true, false]) {
        final links = _conjugates(
          bit,
          byRow ? 0 : size,
          byRow ? size : _firstBox,
        );
        // Coordenada que precisa coincidir na base: a coluna (ou a linha).
        int cross(int i) => byRow ? colOf[i] : rowOf[i];
        for (var a = 0; a < links.length; a++) {
          for (var b = a + 1; b < links.length; b++) {
            for (final (baseA, roofA) in [
              (links[a][0], links[a][1]),
              (links[a][1], links[a][0]),
            ]) {
              for (final (baseB, roofB) in [
                (links[b][0], links[b][1]),
                (links[b][1], links[b][0]),
              ]) {
                if (cross(baseA) != cross(baseB) ||
                    cross(roofA) == cross(roofB)) {
                  continue;
                }
                if (_eliminateSeenByBoth(roofA, roofB, bit)) {
                  if (recording) {
                    final lines = [
                      for (final i in [baseA, baseB])
                        if (byRow) rowOf[i] else size + colOf[i],
                    ];
                    final cells = [roofA, baseA, baseB, roofB];
                    _record(
                      units: lines,
                      pattern: cells,
                      used: _all(cells, bit),
                      links: [for (final u in lines) (unit: u, bit: bit)],
                    );
                  }
                  lastUnit = byRow ? rowOf[baseA] : size + colOf[baseA];
                  return true;
                }
              }
            }
          }
        }
      }
    }
    return false;
  }

  bool _twoStringKite() {
    for (var v = 1; v <= size; v++) {
      final bit = bitOf(v);
      final rows = _conjugates(bit, 0, size);
      final cols = _conjugates(bit, size, _firstBox);
      for (final row in rows) {
        for (final col in cols) {
          for (final (rowEnd, rowFar) in [(row[0], row[1]), (row[1], row[0])]) {
            for (final (colEnd, colFar) in [
              (col[0], col[1]),
              (col[1], col[0]),
            ]) {
              final cells = {rowEnd, rowFar, colEnd, colFar};
              if (cells.length != 4 || boxOf[rowEnd] != boxOf[colEnd]) {
                continue;
              }
              if (_eliminateSeenByBoth(rowFar, colFar, bit)) {
                if (recording) {
                  final lines = [rowOf[rowEnd], size + colOf[colEnd]];
                  final cells = [rowFar, rowEnd, colEnd, colFar];
                  _record(
                    units: lines,
                    pattern: cells,
                    used: _all(cells, bit),
                    links: [for (final u in lines) (unit: u, bit: bit)],
                  );
                }
                lastUnit = rowOf[rowEnd];
                return true;
              }
            }
          }
        }
      }
    }
    return false;
  }

  bool _xyWing() {
    for (var pivot = 0; pivot < cellCount; pivot++) {
      final pm = cand[pivot];
      if (values[pivot] != 0 || bitCount[pm] != 2) continue;
      final pincers = [
        for (final p in _peers[pivot])
          if (values[p] == 0 &&
              bitCount[cand[p]] == 2 &&
              bitCount[cand[p] & pm] == 1)
            p,
      ];
      for (var a = 0; a < pincers.length; a++) {
        for (var b = a + 1; b < pincers.length; b++) {
          final x = pincers[a];
          final y = pincers[b];
          final cx = cand[x];
          final cy = cand[y];
          // As pinças usam números diferentes do pivô e dividem o terceiro.
          if (cx & pm == cy & pm) continue;
          final z = cx & cy & ~pm;
          if (z == 0 || bitCount[z] != 1) continue;
          var changed = false;
          for (var i = 0; i < cellCount; i++) {
            if (i != pivot && _sees(i, x) && _sees(i, y)) {
              changed |= eliminate(i, z);
            }
          }
          if (changed) {
            if (recording) _recordWing(pivot, x, y);
            lastUnit = _firstBox + boxOf[pivot];
            return true;
          }
        }
      }
    }
    return false;
  }

  void _recordWing(int pivot, int x, int y) => _record(
    units: [_firstBox + boxOf[pivot]],
    pattern: [pivot, x, y],
    used: _all([pivot, x, y]),
    naked: [pivot, x, y],
  );

  bool _xyzWing() {
    for (var pivot = 0; pivot < cellCount; pivot++) {
      final pm = cand[pivot];
      if (values[pivot] != 0 || bitCount[pm] != 3) continue;
      final pincers = [
        for (final p in _peers[pivot])
          if (values[p] == 0 && bitCount[cand[p]] == 2 && cand[p] & ~pm == 0) p,
      ];
      for (var a = 0; a < pincers.length; a++) {
        for (var b = a + 1; b < pincers.length; b++) {
          final x = pincers[a];
          final y = pincers[b];
          if (cand[x] | cand[y] != pm) continue;
          final z = cand[x] & cand[y];
          if (bitCount[z] != 1) continue;
          var changed = false;
          for (var i = 0; i < cellCount; i++) {
            if (i != pivot &&
                i != x &&
                i != y &&
                _sees(i, pivot) &&
                _sees(i, x) &&
                _sees(i, y)) {
              changed |= eliminate(i, z);
            }
          }
          if (changed) {
            if (recording) _recordWing(pivot, x, y);
            lastUnit = _firstBox + boxOf[pivot];
            return true;
          }
        }
      }
    }
    return false;
  }

  /// Células vazias com exatamente dois candidatos.
  List<int> _bivalues() => [
    for (var i = 0; i < cellCount; i++)
      if (values[i] == 0 && bitCount[cand[i]] == 2) i,
  ];

  /// Algum candidato [bit] está numa célula que vê [a] e [b].
  bool _seenByBoth(int a, int b, int bit) {
    for (final i in _peers[a]) {
      if (i != b && cand[i] & bit != 0 && _sees(i, b)) return true;
    }
    return false;
  }

  bool _wWing() {
    final pairs = _bivalues();
    for (var j = 0; j < pairs.length; j++) {
      for (var k = j + 1; k < pairs.length; k++) {
        final a = pairs[j];
        final b = pairs[k];
        if (cand[a] != cand[b] || _sees(a, b)) continue;
        for (var v = 1; v <= size; v++) {
          final link = bitOf(v);
          final out = cand[a] & ~link;
          if (cand[a] & link == 0 || !_seenByBoth(a, b, out)) continue;
          for (var u = 0; u < units.length; u++) {
            final spots = _spots(units[u], link);
            if (spots.length != 2 || spots.contains(a) || spots.contains(b)) {
              continue;
            }
            // Um dos dois lugares é do número: ele tira o número de a ou de b,
            // que então fica com o outro.
            final [p, q] = spots;
            final straight = _sees(p, a) && _sees(q, b);
            if (!straight && !(_sees(q, a) && _sees(p, b))) continue;
            _eliminateSeenByBoth(a, b, out);
            if (recording) {
              final ends = straight ? [p, q] : [q, p];
              _record(
                units: [u],
                pattern: [a, ...ends, b],
                used: _all([a]) + _all(ends, link) + _all([b]),
                naked: [a, b],
                links: [(unit: u, bit: link)],
              );
            }
            lastUnit = u;
            return true;
          }
        }
      }
    }
    return false;
  }

  bool _uniqueRectangle() {
    final Variant(:diagonals, :boxRows, :boxCols) = _g.variant;
    // Trocar os dois números repetiria um deles numa diagonal: não haveria
    // segunda solução, e o argumento não vale.
    if (diagonals) return false;
    for (var r1 = 0; r1 < size; r1++) {
      for (var r2 = r1 + 1; r2 < size; r2++) {
        for (var c1 = 0; c1 < size; c1++) {
          for (var c2 = c1 + 1; c2 < size; c2++) {
            // Dois blocos: as linhas na mesma faixa ou as colunas na mesma
            // pilha, não as duas coisas.
            if ((r1 ~/ boxRows == r2 ~/ boxRows) ==
                (c1 ~/ boxCols == c2 ~/ boxCols)) {
              continue;
            }
            final corners = [
              r1 * size + c1,
              r1 * size + c2,
              r2 * size + c2,
              r2 * size + c1,
            ];
            for (final target in corners) {
              final others = [
                for (final i in corners)
                  if (i != target) i,
              ];
              final pair = cand[others.first];
              // Célula preenchida tem máscara 0 e também cai aqui.
              if (bitCount[pair] != 2 ||
                  cand[others[1]] != pair ||
                  cand[others[2]] != pair ||
                  cand[target] & pair != pair ||
                  cand[target] == pair) {
                continue;
              }
              eliminate(target, pair);
              if (recording) {
                _record(
                  units: [r1, r2, size + c1, size + c2],
                  pattern: corners,
                  used: _all(others),
                  naked: others,
                );
              }
              lastUnit = r1;
              return true;
            }
          }
        }
      }
    }
    return false;
  }

  /// Maior cadeia procurada: mais longa que isso é difícil de acompanhar.
  static const maxChain = 8;

  /// Procura a cadeia mais curta. Com três células seria um XY-Wing.
  bool _xyChain() {
    final pairs = _bivalues();
    for (var length = 4; length <= maxChain; length++) {
      if (pairs.length < length) return false;
      for (final start in pairs) {
        var mask = cand[start];
        while (mask != 0) {
          final z = mask & -mask;
          mask &= mask - 1;
          final chain = [start];
          if (_extendChain(chain, cand[start] & ~z, z, length, pairs)) {
            return true;
          }
        }
      }
    }
    return false;
  }

  /// Estende [chain] até [length] células. Se a primeira não for [z], a última
  /// até agora é [carry], e a próxima precisa ver essa última e ter [carry].
  bool _extendChain(
    List<int> chain,
    int carry,
    int z,
    int length,
    List<int> pairs,
  ) {
    final last = chain.last;
    for (final next in pairs) {
      if (cand[next] & carry == 0 || !_sees(last, next)) continue;
      if (chain.contains(next)) continue;
      final out = cand[next] & ~carry;
      if (chain.length + 1 < length) {
        chain.add(next);
        if (_extendChain(chain, out, z, length, pairs)) return true;
        chain.removeLast();
        continue;
      }
      // Cada cadeia aparece nos dois sentidos; basta um.
      if (out != z || next < chain.first) continue;
      if (!_eliminateSeenByBoth(chain.first, next, z)) continue;
      if (recording) {
        final cells = [...chain, next];
        _record(
          units: [_firstBox + boxOf[cells.first], _firstBox + boxOf[next]],
          pattern: cells,
          used: _all(cells),
          naked: cells,
        );
      }
      lastUnit = _firstBox + boxOf[chain.first];
      return true;
    }
    return false;
  }

  /// Supõe cada candidato das células com dois e propaga só singles. Se der
  /// absurdo, o candidato sai.
  bool _contradiction() {
    for (var i = 0; i < cellCount; i++) {
      if (values[i] != 0 || bitCount[cand[i]] != 2) continue;
      var mask = cand[i];
      while (mask != 0) {
        final v = lowestValue(mask);
        mask &= mask - 1;
        final trial = clone()..place(i, v);
        if (trial._propagateSingles()) {
          eliminate(i, bitOf(v));
          if (recording) {
            _record(
              units: [_firstBox + boxOf[i]],
              pattern: [i],
              used: [(cell: i, value: v)],
            );
            needs = null;
          }
          lastUnit = _firstBox + boxOf[i];
          return true;
        }
      }
    }
    return false;
  }

  /// Aplica singles até travar. Devolve `true` se chegou a um absurdo.
  bool _propagateSingles() {
    while (true) {
      if (isBroken) return true;
      if (isSolved) return false;
      if (!(_hiddenSingle(0, units.length) || _nakedSingle())) return false;
    }
  }
}

/// Combinações de [k] elementos de [items], em ordem.
Iterable<List<int>> _combinations(List<int> items, int k) sync* {
  final n = items.length;
  final idx = List<int>.generate(k, (i) => i);
  while (true) {
    yield [for (final j in idx) items[j]];
    var p = k - 1;
    while (p >= 0 && idx[p] == n - k + p) {
      p--;
    }
    if (p < 0) return;
    idx[p]++;
    for (var q = p + 1; q < k; q++) {
      idx[q] = idx[q - 1] + 1;
    }
  }
}
