import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/usecases/resume_saved_game.dart';
import 'package:sudoku/presentation/di.dart';

/// Partida em andamento de um modo. Lida só com a tela dele aberta, nunca ao
/// abrir o app.
final FutureProviderFamily<GameSession?, GameMode> modeSavedProvider =
    FutureProvider.autoDispose.family(
      (ref, mode) =>
          ResumeSavedGame(ref.watch(modeRepositoryProvider).gameOf(mode))(),
    );
