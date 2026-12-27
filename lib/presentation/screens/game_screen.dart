import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/duel_controller.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/game_place.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';
import 'package:sudoku/presentation/widgets/confirm_dialog.dart';
import 'package:sudoku/presentation/widgets/duel_warning.dart';
import 'package:sudoku/presentation/widgets/elapsed_text.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/hint_panel.dart';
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
  static const settingsKey = Key('game-settings');
  static const giveUpKey = Key('game-give-up');
  static const fillNotesKey = Key('game-fill-notes');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameControllerProvider);
    final settings = ref.watch(gameSettingsProvider);
    final controller = ref.read(gameControllerProvider.notifier);
    final place = ref.watch(gamePlaceProvider);
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);

    ref.listen(gameControllerProvider, (prev, next) {
      final finished = next != null && next.session.isCompleted;
      final wasFinished = prev != null && prev.session.isCompleted;
      if (finished && !wasFinished) unawaited(_finish(context, ref, place));
    });

    if (state == null || state.session.isCompleted) {
      // Sem partida (ou já concluída): nada a mostrar além do fundo.
      return const Scaffold(body: SizedBox.shrink());
    }
    final session = state.session;
    final paused = session.isPaused;
    final explaining = !paused && state.hint != null;

    void leave() {
      controller.pause();
      if (place.duelId != null) warnClockRunning(context);
      goFromGame(context, ref, place.exit);
    }

    Future<void> giveUp() async {
      final ok = await confirmAction(
        context,
        title: l.duelGiveUpTitle,
        body: l.duelGiveUpBody,
        confirm: l.duelGiveUp,
      );
      if (!ok || !context.mounted) return;
      final result = await ref
          .read(duelControllerProvider.notifier)
          .giveUp(place.duelId!, mistakes: controller.mistakes);
      if (!context.mounted) return;
      if (result.isOk) {
        context.go(place.done);
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.duelFailed)));
      }
    }

    Future<void> openSettings() async {
      final wasRunning = controller.isRunning;
      final hides = controller.hideCount;
      controller.pause();
      await context.push(Routes.settings);
      // Se o app saiu da tela enquanto as configurações estavam abertas, a
      // partida fica pausada: a pessoa não estava olhando (QA-08).
      if (wasRunning && controller.hideCount == hides) controller.resume();
    }

    // Com o destaque de erros desligado, a conta inclui os errados: a tecla
    // some e o contador zera com nove ocorrências, certas ou não (JE-08).
    int remaining(int n) =>
        session.remaining(n, countMistakes: !settings.highlightErrors);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Voltar fecha a dica antes de sair da partida.
        explaining ? controller.closeHint() : leave();
      },
      child: _Announcer(
        child: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: Column(
                children: [
                  TopBar(
                    leading: IconAction(
                      icon: Icons.arrow_back,
                      size: 22,
                      tooltip: l.back,
                      onPressed: leave,
                    ),
                    title: _Title(
                      level: sessionLabel(context, session),
                      place: place,
                    ),
                    // As configurações pausam o jogo, o que o duelo não faz.
                    trailing: place.duelId == null
                        ? IconAction(
                            key: settingsKey,
                            icon: Icons.settings_outlined,
                            tooltip: l.settings,
                            onPressed: openSettings,
                          )
                        : MediaQuery.withClampedTextScaling(
                            maxScaleFactor: 1.3,
                            child: GhostButton(
                              key: giveUpKey,
                              label: l.duelGiveUp,
                              expand: false,
                              onPressed: giveUp,
                            ),
                          ),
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
                                  if (!paused && place.rules.canPause)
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
                            // Com o destaque de erros desligado, o contador
                            // some da partida e o total aparece só na
                            // conclusão (DS-10, JE-08).
                            if (settings.highlightErrors) ...[
                              const SizedBox(width: SudokuTokens.space2),
                              _MistakesLabel(
                                key: mistakesKey,
                                count: session.mistakes,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: SudokuTokens.space3),
                  Expanded(
                    child: CustomMultiChildLayout(
                      delegate: _BoardAndControls(),
                      children: [
                        LayoutId(
                          id: _Slot.board,
                          child: paused
                              ? _PausedBoard(label: l.gamePaused)
                              : const SudokuBoard(),
                        ),
                        LayoutId(
                          id: _Slot.controls,
                          // Com a dica aberta, os controles somem mas guardam o
                          // lugar: o tabuleiro não muda de tamanho.
                          child: Visibility(
                            visible: !explaining,
                            maintainState: true,
                            maintainAnimation: true,
                            maintainSize: true,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (paused) ...[
                                  const SizedBox(height: SudokuTokens.space6),
                                  PrimaryButton(
                                    key: resumeKey,
                                    label: l.resume,
                                    onPressed: controller.resume,
                                  ),
                                  const SizedBox(height: SudokuTokens.space2),
                                  GhostButton(
                                    label: place.puzzle != null
                                        ? l.backToCalendar
                                        : place.mode != null
                                        ? l.back
                                        : l.backToHome,
                                    onPressed: leave,
                                  ),
                                ] else ...[
                                  const _StatusLine(),
                                  GameToolbar(
                                    pencil: state.pencil,
                                    canUndo: session.canUndo,
                                    canRedo: session.canRedo,
                                    onUndo: controller.undo,
                                    onRedo: controller.redo,
                                    onPencil: controller.togglePencil,
                                    onHint: place.rules.canHint
                                        ? controller.hint
                                        : null,
                                  ),
                                  const SizedBox(height: SudokuTokens.space3),
                                  NumberPad(
                                    count: session.variant.size,
                                    remaining: remaining,
                                    hideCompleted:
                                        settings.hideCompletedNumbers,
                                    pencil: state.pencil,
                                    numberFirst: settings.numberFirst,
                                    pinned: state.pinnedNumber,
                                    onNumber: controller.inputNumber,
                                    onErase: controller.erase,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (explaining)
                          LayoutId(id: _Slot.panel, child: const HintPanel()),
                      ],
                    ),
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

/// Vai para a conclusão. O duelo espera o resultado ser gravado, porque a
/// próxima tela o mostra.
Future<void> _finish(
  BuildContext context,
  WidgetRef ref,
  GamePlace place,
) async {
  if (place.duelId != null) {
    await ref.read(gameControllerProvider.notifier).finished;
  }
  if (context.mounted) context.go(place.done);
}

/// O nível e, no desafio diário, o dia do tabuleiro embaixo. A barra tem altura
/// fixa: com a fonte ampliada, as duas linhas encolhem juntas.
class _Title extends StatelessWidget {
  const new({required this.level, required this.place});

  final String level;
  final GamePlace place;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final date = place.puzzle?.date;
    if (date == null) {
      return Semantics(
        header: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(place.duelId == null ? level : l.duelLevel(level)),
        ),
      );
    }
    return Semantics(
      header: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: MergeSemantics(
          child: Column(
            children: [
              Text(level),
              Text(
                l.dailyOn(l.dailyDay(date.asDateTime)),
                style: SudokuTokens.caption.copyWith(
                  color: SudokuTokens.of(context).inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _Slot { board, controls, panel }

/// Controles embaixo, na zona do polegar, e o tabuleiro centrado no espaço que
/// sobra (DS-07). O painel da dica cobre os controles e aproveita a folga
/// abaixo do tabuleiro, sem mexer nele.
class _BoardAndControls extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final controls = layoutChild(
      _Slot.controls,
      BoxConstraints(
        minWidth: size.width,
        maxWidth: size.width,
        maxHeight: size.height,
      ),
    );
    positionChild(_Slot.controls, Offset(0, size.height - controls.height));
    final room = size.height - controls.height;
    final side = math.min(size.width, room);
    final top = (room - side) / 2;
    layoutChild(_Slot.board, BoxConstraints.tight(Size.square(side)));
    positionChild(_Slot.board, Offset((size.width - side) / 2, top));
    if (!hasChild(_Slot.panel)) return;
    final panelTop = top + side + SudokuTokens.space3;
    layoutChild(
      _Slot.panel,
      BoxConstraints.tight(Size(size.width, size.height - panelTop)),
    );
    positionChild(_Slot.panel, Offset(0, panelTop));
  }

  @override
  bool shouldRelayout(_BoardAndControls oldDelegate) => false;
}

/// Linha curta entre o tabuleiro e as ações: diz o que fazer na primeira
/// jogada (NU-03), lembra que o lápis está ligado (NU-05) e explica um toque
/// ignorado (NU-04). Com o lápis ligado, traz a ação de preencher todas as
/// anotações.
class _StatusLine extends ConsumerWidget {
  const new();

  static const lineKey = Key('game-status-line');

  /// Altura de toque do botão; fixa, para o tabuleiro não mudar de tamanho
  /// quando o botão aparece.
  static const double height = SudokuTokens.minTouch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(gameControllerProvider);
    if (state == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final numberFirst = ref.watch(
      gameSettingsProvider.select((s) => s.numberFirst),
    );
    final event = state.event;
    final caption = SudokuTokens.caption.copyWith(color: t.inkMuted);
    final String text;
    var canFill = false;
    if (event != null && event.isRejection) {
      text = event.kind == GameEventKind.rejectedGiven
          ? l.givenCell
          : l.filledCell;
    } else if (event?.kind == GameEventKind.hint) {
      // A dica pode não ser a da célula que estava selecionada.
      final i = event!.cell!;
      text = l.hintPlaced(
        state.session.board[i].value,
        state.session.variant.rowOf(i) + 1,
        state.session.variant.colOf(i) + 1,
      );
    } else if (state.pencil) {
      text = l.pencilOn;
      canFill = true;
    } else if (state.pinnedNumber case final n?) {
      text = l.numberPinned(n);
    } else if (!state.session.canUndo && state.selected == null) {
      text = numberFirst ? l.numberFirstHelp : l.boardHelp;
    } else {
      text = '';
    }
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: SizedBox(
        height: height,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                text,
                key: lineKey,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: caption,
              ),
            ),
            if (canFill) ...[
              const SizedBox(width: SudokuTokens.space2),
              TextButton.icon(
                key: GameScreen.fillNotesKey,
                onPressed: ref.read(gameControllerProvider.notifier).fillNotes,
                style: TextButton.styleFrom(
                  foregroundColor: t.ink,
                  minimumSize: const Size(0, SudokuTokens.minTouch),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  textStyle: Theme.of(context).textTheme.labelLarge
                      ?.merge(caption.copyWith(fontWeight: FontWeight.w600)),
                ),
                icon: const Icon(Icons.apps, size: 16),
                label: Text(l.fillNotes),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Anuncia ao leitor de tela o resultado de cada jogada, já que o tabuleiro
/// não muda o foco (QA-01, QA-02).
class _Announcer extends ConsumerWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(gameControllerProvider.select((s) => s?.event), (_, event) {
      final st = ref.read(gameControllerProvider);
      if (event == null || st == null) return;
      final l = AppLocalizations.of(context);
      final i = event.cell;
      if (i == null) {
        final text = switch (event.kind) {
          GameEventKind.undone => l.moveUndone,
          GameEventKind.redone => l.moveRedone,
          _ => l.notesFilled,
        };
        unawaited(
          SemanticsService.sendAnnouncement(
            View.of(context),
            text,
            Directionality.of(context),
          ),
        );
        return;
      }
      final row = st.session.variant.rowOf(i) + 1;
      final col = st.session.variant.colOf(i) + 1;
      final value = st.session.board[i].value;
      final settings = ref.read(gameSettingsProvider);
      final showErrors = settings.highlightErrors;
      String describe() => describeCell(
        l,
        st.session,
        i,
        showErrors: showErrors,
        showConflicts: settings.highlightConflicts,
      );
      final repeated =
          settings.highlightConflicts && st.session.board.conflicts.contains(i);
      String placed(String text) => repeated ? l.cellRepeated(text) : text;
      final message = switch (event.kind) {
        GameEventKind.placed => placed(l.movePlaced(value, row, col)),
        GameEventKind.mistake => placed(
          showErrors
              ? l.moveWrong(value, row, col)
              : l.movePlaced(value, row, col),
        ),
        GameEventKind.noted || GameEventKind.notesFilled => describe(),
        GameEventKind.erased => l.moveErased(row, col),
        GameEventKind.hint => l.hintPlaced(value, row, col),
        GameEventKind.undone => '${l.moveUndone}. ${describe()}',
        GameEventKind.redone => '${l.moveRedone}. ${describe()}',
        GameEventKind.rejectedGiven => l.givenCell,
        GameEventKind.rejectedFilled => l.filledCell,
      };
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          message,
          Directionality.of(context),
        ),
      );
    });
    ref.listen(gameControllerProvider.select((s) => s?.session.isPaused), (
      prev,
      paused,
    ) {
      if (prev == null || paused == null || prev == paused) return;
      final l = AppLocalizations.of(context);
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          paused ? l.gamePaused : l.resume,
          Directionality.of(context),
        ),
      );
    });
    return child;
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
      liveRegion: true,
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
    // Rótulo numa pílula, legível sobre os números apagados (DS-08).
    return Stack(
      alignment: Alignment.center,
      children: [
        const Opacity(
          opacity: 0.25,
          child: IgnorePointer(child: ExcludeSemantics(child: SudokuBoard())),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(SudokuTokens.radiusMd),
            boxShadow: const [
              BoxShadow(
                color: Color(0x261A1714),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: SudokuTokens.title.copyWith(color: t.ink),
            ),
          ),
        ),
      ],
    );
  }
}
