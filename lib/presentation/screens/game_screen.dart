import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app/routes.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/settings_controller.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';
import 'package:sudoku/presentation/widgets/elapsed_text.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/number_pad.dart';
import 'package:sudoku/presentation/widgets/sudoku_board.dart';

/// Tela de jogo: tabuleiro, cronômetro, erros, ações e teclado. Pausada, o
/// tabuleiro fica esmaecido e o teclado dá lugar a "Retomar".
class GameScreen extends ConsumerWidget {
  const new({super.key});

  static const pauseKey = Key('game-pause');
  static const resumeKey = Key('game-resume');
  static const mistakesKey = Key('game-mistakes');
  static const timerKey = Key('game-timer');
  static const menuKey = Key('game-menu');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameControllerProvider);
    final settings = ref.watch(settingsControllerProvider);
    final controller = ref.read(gameControllerProvider.notifier);
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);

    ref.listen(gameControllerProvider, (prev, next) {
      final finished = next != null && next.session.isCompleted;
      final wasFinished = prev != null && prev.session.isCompleted;
      if (finished && !wasFinished) context.go(Routes.done);
    });

    if (state == null || state.session.isCompleted) {
      // Sem partida (ou já concluída): nada a mostrar além do fundo.
      return const Scaffold(body: SizedBox.shrink());
    }
    final session = state.session;
    final paused = session.isPaused;

    void leave() {
      controller.pause();
      context.go(Routes.home);
    }

    Future<void> openSettings() async {
      final wasRunning = controller.isRunning;
      controller.pause();
      await context.push(Routes.settings);
      if (wasRunning) controller.resume();
    }

    final hidden = settings.hideCompletedNumbers
        ? {
            for (var n = 1; n <= 9; n++)
              if (session.isNumberComplete(n)) n,
          }
        : const <int>{};

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) leave();
      },
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              children: [
                TopBar(
                  leading: IconAction(
                    icon: Icons.arrow_back_ios_new,
                    size: 20,
                    tooltip: l.back,
                    onPressed: leave,
                  ),
                  title: Text(difficultyLabel(context, session.difficulty)),
                  trailing: _GameMenu(onSettings: openSettings),
                ),
                const SizedBox(height: SudokuTokens.space3),
                SizedBox(
                  height: SudokuTokens.minTouch,
                  // Linha de altura fixa: a fonte do sistema amplia até 1,5×.
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.5,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                if (settings.showTimer)
                                  Flexible(
                                    child: ElapsedText(
                                      key: timerKey,
                                      builder: (context, time) => Text(
                                        paused ? l.pausedTimer(time) : time,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: SudokuTokens.timer.copyWith(
                                          color: t.inkMuted,
                                        ),
                                      ),
                                    ),
                                  ),
                                if (!paused)
                                  IconAction(
                                    key: pauseKey,
                                    icon: Icons.pause,
                                    size: 20,
                                    tooltip: l.pause,
                                    onPressed: controller.pause,
                                  ),
                                if (paused && !settings.showTimer)
                                  Flexible(
                                    child: Text(
                                      l.paused,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: SudokuTokens.timer.copyWith(
                                        color: t.inkMuted,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: SudokuTokens.space2),
                          _MistakesLabel(
                            key: mistakesKey,
                            count: session.mistakes,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: SudokuTokens.space3),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, c) {
                      // O tabuleiro fica com o maior quadrado que cabe,
                      // reservando a barra de ações logo abaixo dele.
                      const toolbarSpace =
                          SudokuTokens.minTouch + SudokuTokens.space3;
                      final side = math
                          .max(
                            0,
                            math.min(c.maxWidth, c.maxHeight - toolbarSpace),
                          )
                          .toDouble();
                      return Column(
                        children: [
                          SizedBox.square(
                            dimension: side,
                            child: paused
                                ? _PausedBoard(label: l.gamePaused)
                                : const SudokuBoard(),
                          ),
                          const SizedBox(height: SudokuTokens.space3),
                          if (!paused)
                            GameToolbar(
                              pencil: state.pencil,
                              canUndo: session.canUndo,
                              canRedo: session.canRedo,
                              onUndo: controller.undo,
                              onRedo: controller.redo,
                              onPencil: controller.togglePencil,
                              onHint: controller.hint,
                            ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: SudokuTokens.space3),
                if (paused)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PrimaryButton(
                        key: resumeKey,
                        label: l.resume,
                        onPressed: controller.resume,
                      ),
                      const SizedBox(height: SudokuTokens.space2),
                      GhostButton(label: l.backToHome, onPressed: leave),
                    ],
                  )
                else
                  NumberPad(
                    hidden: hidden,
                    onNumber: controller.inputNumber,
                    onErase: controller.erase,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MistakesLabel extends StatelessWidget {
  const new({required this.count, super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final style = SudokuTokens.timer.copyWith(
      fontWeight: FontWeight.w400,
      color: t.inkMuted,
    );
    return Semantics(
      label: l.mistakesLabel(count),
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          text: '${l.mistakes} ',
          style: style,
          children: [
            TextSpan(
              text: '$count',
              style: style.copyWith(
                color: count > 0 ? t.error : t.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tabuleiro esmaecido durante a pausa: continua visível, mas apagado.
class _PausedBoard extends StatelessWidget {
  const new({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    return Stack(
      alignment: Alignment.center,
      children: [
        const Opacity(
          opacity: 0.25,
          child: IgnorePointer(child: ExcludeSemantics(child: SudokuBoard())),
        ),
        Text(
          label,
          textAlign: TextAlign.center,
          style: SudokuTokens.title.copyWith(color: t.ink),
        ),
      ],
    );
  }
}

class _GameMenu extends StatelessWidget {
  const new({required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    return PopupMenuButton<void>(
      key: GameScreen.menuKey,
      tooltip: l.moreOptions,
      icon: Icon(Icons.more_horiz, color: t.ink),
      color: t.surface,
      itemBuilder: (context) => [
        PopupMenuItem<void>(
          onTap: onSettings,
          child: Text(l.settings, style: SudokuTokens.body),
        ),
      ],
    );
  }
}
