import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/usecases/resume_saved_game.dart';
import 'package:sudoku/presentation/controllers/game_place.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/routes.dart';

/// Abre a partida guardada de [mode] para as telas de jogo em [child]. Sem
/// nenhuma, volta à tela do modo.
class ModeGameScope extends ConsumerStatefulWidget {
  const new({required this.mode, required this.child, super.key});

  final GameMode mode;
  final Widget child;

  @override
  ConsumerState<ModeGameScope> createState() => _ModeGameScopeState();
}

class _ModeGameScopeState extends ConsumerState<ModeGameScope> {
  GameSession? _session;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    final games = ref.read(modeRepositoryProvider).gameOf(widget.mode);
    final session = await ResumeSavedGame(games)();
    if (!mounted) return;
    if (session == null) {
      context.go(Routes.modePage(widget.mode));
    } else {
      setState(() => _session = session);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    // A leitura leva poucos milissegundos: sem indicador, que só piscaria.
    if (session == null) return const Scaffold(body: SizedBox.shrink());
    return GameScope(
      place: GamePlace.mode(widget.mode),
      games: ref.read(modeRepositoryProvider).gameOf(widget.mode),
      session: session,
      generator: switch (session.technique) {
        final t? => ref.read(modePuzzlesProvider).training(t),
        null => ref.read(modePuzzlesProvider).variant(session.variant),
      },
      child: widget.child,
    );
  }
}
