import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/usecases/open_daily_puzzle.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/game_place.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';

/// Abre a partida de [puzzle] e a entrega às telas de jogo em [child], separada
/// da partida normal e das de outros dias.
class DailyGameScope extends ConsumerStatefulWidget {
  const new({required this.puzzle, required this.child, super.key});

  final DailyPuzzle puzzle;
  final Widget child;

  @override
  ConsumerState<DailyGameScope> createState() => _DailyGameScopeState();
}

class _DailyGameScopeState extends ConsumerState<DailyGameScope> {
  Result<GameSession>? _opened;

  /// A abertura já passou de 150 ms: só então aparece o indicador, para não
  /// piscar.
  bool _slow = false;
  Timer? _slowTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  Future<void> _open() async {
    _slowTimer = Timer(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _slow = true);
    });
    final result = await OpenDailyPuzzle(
      ref.read(dailyRepositoryProvider),
      ref.read(dailyPuzzleSourceProvider),
      ref.read(todayProvider),
    )(widget.puzzle);
    _slowTimer?.cancel();
    if (!mounted) return;
    if (result case Err(:final error)) {
      developer.log('diário não abriu', name: 'sudoku.daily', error: error);
    }
    setState(() {
      _opened = result;
      _slow = false;
    });
  }

  void _retry() {
    setState(() => _opened = null);
    unawaited(_open());
  }

  @override
  Widget build(BuildContext context) => switch (_opened) {
    Ok(value: final session) => GameScope(
      place: GamePlace.daily(widget.puzzle),
      games: ref.read(dailyRepositoryProvider).gameOf(widget.puzzle),
      session: session,
      child: widget.child,
    ),
    Err() => _Failed(onRetry: _retry),
    null => Scaffold(
      body: Center(
        child: _slow
            ? CircularProgressIndicator(
                color: SudokuTokens.of(context).inkMuted,
              )
            : null,
      ),
    ),
  };
}

class _Failed extends StatelessWidget {
  const new({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(SudokuTokens.space4),
            child: Column(
              children: [
                Text(
                  l.dailyOpenFailed,
                  textAlign: TextAlign.center,
                  style: SudokuTokens.body.copyWith(
                    color: SudokuTokens.of(context).ink,
                  ),
                ),
                const SizedBox(height: SudokuTokens.space6),
                PrimaryButton(label: l.tryAgain, onPressed: onRetry),
                const SizedBox(height: SudokuTokens.space2),
                GhostButton(
                  label: l.backToCalendar,
                  onPressed: () => context.go(Routes.daily),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
