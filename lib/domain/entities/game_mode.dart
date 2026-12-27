import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/variant.dart';

/// Modos à parte do clássico. Cada um guarda a própria partida.
///
/// Os nomes vão para os arquivos e os endereços das telas: não podem mudar.
enum GameMode {
  /// Um tabuleiro que não se resolve sem a técnica escolhida.
  training,

  /// 6×6, sem o Especialista: as cadeias não cabem num tabuleiro pequeno.
  mini(
    variant: Variant.mini,
    levels: [Difficulty.easy, Difficulty.medium, Difficulty.hard],
  ),

  /// Clássico com as duas diagonais.
  diagonal(variant: Variant.diagonal, levels: Difficulty.values);

  new({this.variant = Variant.classic, this.levels = const []});

  final Variant variant;

  /// Níveis a escolher; vazio no treino, que escolhe a técnica.
  final List<Difficulty> levels;
}
