import 'dart:async';

import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';

/// Guarda os duelos e a partida do duelo em andamento, longe da partida normal
/// e das do desafio diário.
abstract interface class DuelRepository {
  Future<Result<DuelBook>> load();

  /// Lê, aplica [change] e grava num passo só. O pedido entra na fila na hora,
  /// mesmo que [change] demore. Devolve o que ficou guardado.
  Future<Result<DuelBook>> update(
    FutureOr<DuelBook> Function(DuelBook current) change,
  );

  /// O tabuleiro do duelo em andamento.
  GameRepository get game;
}
