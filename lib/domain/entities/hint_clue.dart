import 'package:meta/meta.dart';

/// Raciocínio que leva ao próximo número.
enum HintTechnique {
  /// Não é uma técnica: há um número errado a corrigir antes.
  mistake,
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
  contradiction,
}

/// Primeiro passo da dica: qual técnica usar e onde olhar, sem o valor.
@immutable
final class HintClue {
  const new({required this.technique, required this.unit, required this.cell});

  final HintTechnique technique;

  /// Onde olhar: 0 a 8 são as linhas, 9 a 17 as colunas e 18 a 26 os blocos.
  final int unit;

  /// Célula que o segundo passo revela.
  final int cell;

  @override
  bool operator ==(Object other) =>
      other is HintClue &&
      other.technique == technique &&
      other.unit == unit &&
      other.cell == cell;

  @override
  int get hashCode => Object.hash(technique, unit, cell);
}
