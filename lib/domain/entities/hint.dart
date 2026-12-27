import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/board.dart';

/// Raciocínio que leva ao próximo número.
enum HintTechnique {
  hiddenSingleBox,
  hiddenSingleLine,
  nakedSingle,
  pointing,
  claiming,
  nakedPair,
  xWing,
  hiddenPair,
  nakedTriple,
  swordfish,
  hiddenTriple,
  skyscraper,
  twoStringKite,
  xyWing,
  xyzWing,
  wWing,
  uniqueRectangle,
  xyChain,
  contradiction;

  /// Técnicas que dá para treinar, da mais simples à mais difícil. Ver o
  /// único lugar de um número é uma só, no bloco, na linha ou na coluna; a
  /// contradição é tentativa e erro.
  static final List<HintTechnique> trainable = List.unmodifiable([
    for (final t in values)
      if (t != hiddenSingleLine && t != contradiction) t,
  ]);
}

/// Um candidato: um número que ainda pode ficar numa célula.
typedef HintCandidate = ({int cell, int value});

/// Um passo do raciocínio até o próximo número.
@immutable
final class HintStep {
  const new({
    required this.technique,
    required this.units,
    required this.pattern,
    required this.used,
    required this.eliminated,
    this.placement,
  });

  final HintTechnique technique;

  /// Onde olhar: 0 a 8 são as linhas, 9 a 17 as colunas, 18 a 26 os blocos e
  /// 27 e 28 as diagonais: a que desce para a direita e a que sobe. Vale em
  /// qualquer tabuleiro: o 6×6 só usa os seis primeiros de cada.
  final List<int> units;

  /// Células que formam o padrão, na ordem em que a explicação as cita.
  final List<int> pattern;

  /// Candidatos em que o raciocínio se apoia.
  final List<HintCandidate> used;

  /// Candidatos descartados. Vazio no passo que coloca o número.
  final List<HintCandidate> eliminated;

  /// Número a que o raciocínio chega, só no último passo.
  final HintCandidate? placement;
}

/// O que a dica tem a dizer sobre um tabuleiro.
@immutable
sealed class Hint {
  const new();

  /// Célula cujo número a dica revela.
  int get cell;
}

/// Há um número errado: sem corrigi-lo, nenhuma dedução vale.
final class MistakeHint extends Hint {
  const new(this.cell);

  @override
  final int cell;
}

/// O próximo número que dá para deduzir, passo a passo.
final class LogicHint extends Hint {
  new(List<HintStep> steps) : steps = List.unmodifiable(steps) {
    if (steps.isEmpty || steps.last.placement == null) {
      throw ArgumentError.value(steps, 'steps', 'precisa acabar num número');
    }
  }

  final List<HintStep> steps;

  @override
  int get cell => steps.last.placement!.cell;

  /// Números possíveis nas células que o passo [index] usa ou muda, antes
  /// dele: o que as regras permitem em [board], menos o que os passos
  /// anteriores descartaram. Não olha as anotações do jogador.
  Map<int, List<int>> candidatesAt(int index, Board board) {
    final step = steps[index];
    final gone = {for (final s in steps.take(index)) ...s.eliminated};
    return {
      for (final i in {
        ...step.pattern,
        for (final c in step.eliminated) c.cell,
      })
        i: [
          for (var v = 1; v <= board.variant.size; v++)
            if (!gone.contains((cell: i, value: v)) &&
                !board.variant.peersOf(i).any((p) => board[p].value == v))
              v,
        ],
    };
  }
}
