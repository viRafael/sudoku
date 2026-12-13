/// Técnicas que um nível exige do jogador.
enum RequiredTechniques {
  /// Resolve-se só com naked e hidden singles.
  singlesOnly,

  /// Qualquer puzzle de solução única.
  any,

  /// Exige técnicas além dos singles.
  beyondSingles,
}

/// Níveis de dificuldade, tratados como dados: cada nível é um perfil com a
/// faixa de pistas iniciais e as técnicas exigidas. Um nível novo é uma
/// entrada nova, sem mudar o gerador.
enum Difficulty {
  easy(minClues: 36, maxClues: 40, techniques: RequiredTechniques.singlesOnly),
  medium(
    minClues: 32,
    maxClues: 35,
    techniques: RequiredTechniques.singlesOnly,
  ),
  hard(minClues: 28, maxClues: 31, techniques: RequiredTechniques.any),
  expert(
    minClues: 22,
    maxClues: 27,
    techniques: RequiredTechniques.beyondSingles,
  );

  new({
    required this.minClues,
    required this.maxClues,
    required this.techniques,
  });

  final int minClues;
  final int maxClues;
  final RequiredTechniques techniques;
}
