import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/game_place.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/board_painter.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';

/// Tela de conclusão: tempo da partida, nova partida no mesmo nível (ou, no
/// desafio diário, volta ao calendário) ou volta ao início. Sem pontuação nem
/// conquistas (RF14).
class CompletionScreen extends ConsumerStatefulWidget {
  const new({super.key});

  static const solvedBoardKey = Key('done-solved-board');
  static const newGameKey = Key('done-new-game');
  static const calendarKey = Key('done-calendar');

  @override
  ConsumerState<CompletionScreen> createState() => _CompletionScreenState();
}

class _CompletionScreenState extends ConsumerState<CompletionScreen> {
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    // Anuncia o resultado ao leitor de tela, que não muda de foco sozinho
    // ao trocar de rota (QA-01).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final session = ref.read(gameControllerProvider)?.session;
      if (!mounted || session == null) return;
      final l = AppLocalizations.of(context);
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          '${l.gameCompleted}. ${formatElapsed(session.elapsed)}. '
          '${l.mistakesCount(session.mistakes)}, '
          '${l.hintsLabel(session.hintsUsed)}.',
          Directionality.of(context),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final state = ref.watch(gameControllerProvider);
    final session = state?.session;
    if (session == null) {
      return const Scaffold(body: SizedBox.shrink());
    }
    final level = sessionLabel(context, session);
    final place = ref.watch(gamePlaceProvider);
    final puzzle = place.puzzle;

    Future<void> newGame() async {
      // Dois toques no mesmo quadro não geram duas partidas (QA-10).
      if (_starting) return;
      setState(() => _starting = true);
      final ok = await ref
          .read(gameControllerProvider.notifier)
          .startNew(session.difficulty);
      if (!context.mounted) return;
      setState(() => _starting = false);
      if (ok) {
        context.go(place.play);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l.generationFailed),
            duration: const Duration(seconds: 8),
            action: SnackBarAction(label: l.tryAgain, onPressed: newGame),
          ),
        );
      }
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) goFromGame(context, ref, place.exit);
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l.gameCompleted,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      height: 36 / 28,
                      fontWeight: FontWeight.w600,
                      color: t.ink,
                    ),
                  ),
                  if (puzzle != null)
                    Text(
                      l.dailyOn(l.dailyDay(puzzle.date.asDateTime)),
                      textAlign: TextAlign.center,
                      style: SudokuTokens.body.copyWith(color: t.inkMuted),
                    ),
                  const SizedBox(height: SudokuTokens.space8),
                  Text(
                    formatElapsed(session.elapsed),
                    style: TextStyle(
                      fontSize: 56,
                      height: 64 / 56,
                      fontWeight: FontWeight.w600,
                      color: t.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: SudokuTokens.space1),
                  Text(
                    l.completionCaption(
                      level,
                      l.mistakesCount(session.mistakes),
                      l.hintsLabel(session.hintsUsed),
                    ),
                    textAlign: TextAlign.center,
                    style: SudokuTokens.caption.copyWith(color: t.inkMuted),
                  ),
                  const SizedBox(height: SudokuTokens.space6),
                  _SolvedBoard(session: session),
                  const SizedBox(height: SudokuTokens.space6),
                  if (puzzle == null)
                    PrimaryButton(
                      key: CompletionScreen.newGameKey,
                      label: session.technique == null
                          ? l.newGameLevel(level)
                          : l.trainingAnother,
                      onPressed: _starting ? null : newGame,
                    )
                  else
                    PrimaryButton(
                      key: CompletionScreen.calendarKey,
                      label: l.backToCalendar,
                      onPressed: () => goFromGame(context, ref, place.exit),
                    ),
                  const SizedBox(height: SudokuTokens.space2),
                  if (place.mode != null)
                    GhostButton(
                      label: session.technique != null
                          ? l.trainingOther
                          : l.modeOtherLevel,
                      onPressed: () => goFromGame(context, ref, place.exit),
                    ),
                  GhostButton(
                    label: l.backToHome,
                    onPressed: () => goFromGame(context, ref, Routes.home),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Miniatura do tabuleiro pronto, sem interação nem efeito. O leitor de tela
/// lê só o nome, não as 81 células.
class _SolvedBoard extends StatelessWidget {
  const new({required this.session});

  final GameSession session;

  static const double side = 216;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: AppLocalizations.of(context).solvedBoard,
      child: CustomPaint(
        key: CompletionScreen.solvedBoardKey,
        size: const Size.square(side),
        painter: BoardPainter(
          session: session,
          tokens: SudokuTokens.of(context),
          fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
          selected: null,
          highlightNumber: null,
          highlightUnits: false,
          showErrors: false,
        ),
      ),
    );
  }
}
