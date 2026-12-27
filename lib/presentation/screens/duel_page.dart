import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/entities/duel_code.dart';
import 'package:sudoku/domain/services/duel_codec.dart';
import 'package:sudoku/domain/usecases/duel_actions.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/duel_controller.dart';
import 'package:sudoku/presentation/duel_text.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';
import 'package:sudoku/presentation/widgets/note_card.dart';
import 'package:sudoku/presentation/widgets/qr_view.dart';

/// Um duelo fora do jogo: o convite antes de jogar e o resultado depois. É a
/// mesma tela para quem convidou e para quem foi convidado.
class DuelPage extends ConsumerWidget {
  const new({required this.id, super.key});

  static const readyKey = Key('duel-ready');
  static const sendKey = Key('duel-send');
  static const copyKey = Key('duel-copy');
  static const rematchKey = Key('duel-rematch');
  static const sendRematchKey = Key('duel-send-rematch');
  static const scanKey = Key('duel-scan-result');
  static const pasteKey = Key('duel-paste-result');
  static const homeKey = Key('duel-home');

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(duelControllerProvider).value?.valueOrNull;
    final duel = book?[id];
    if (book == null || duel == null) {
      final l = AppLocalizations.of(context);
      return _Page(
        title: l.duel,
        // Ainda lendo, ou o duelo não está mais guardado.
        children: [if (book != null) NoteCard(l.duelUnavailable)],
      );
    }
    return switch (duel.state) {
      DuelState.ready => _Invite(key: ValueKey(id), book: book, duel: duel),
      DuelState.playing => _Playing(book: book, duel: duel),
      DuelState.done => _Result(key: ValueKey(id), book: book, duel: duel),
    };
  }
}

class _Page extends StatelessWidget {
  const new({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            TopBar(
              leading: IconAction(
                icon: Icons.arrow_back,
                size: 20,
                tooltip: l.back,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              title: Semantics(
                header: true,
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
              ),
            ),
            const SizedBox(height: SudokuTokens.space4),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Antes de jogar: enviar o convite (só quem o criou), as regras e "Pronto". O
/// tabuleiro não aparece aqui.
class _Invite extends ConsumerStatefulWidget {
  const new({required this.book, required this.duel, super.key});

  final DuelBook book;
  final Duel duel;

  @override
  ConsumerState<_Invite> createState() => _InviteState();
}

class _InviteState extends ConsumerState<_Invite> {
  bool _starting = false;

  Future<void> _start() async {
    if (_starting) return;
    setState(() => _starting = true);
    final id = widget.duel.id;
    final outcome = await ref.read(duelControllerProvider.notifier).start(id);
    if (!mounted) return;
    setState(() => _starting = false);
    final l = AppLocalizations.of(context);
    switch (outcome) {
      case StartOutcome.started || StartOutcome.alreadyStarted:
        ScaffoldMessenger.of(context).clearSnackBars();
        context.go(Routes.duelGame(id));
      case StartOutcome.busy:
        showDuelNotice(context, l.duelBusy);
      case StartOutcome.failed:
        showDuelNotice(context, l.duelStartFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final duel = widget.duel;
    final level = difficultyLabel(context, duel.level);
    final code = DuelActions.inviteOf(widget.book, duel.id);
    return _Page(
      title: duel.previous != null
          ? l.duelRematchLevel(level)
          : code == null
          ? l.duelLevel(level)
          : l.duelInviteLevel(level),
      children: [
        if (duel.theirs != null) ...[
          NoteCard(l.duelOtherFinished),
          const SizedBox(height: SudokuTokens.space4),
        ],
        if (code != null) ...[
          QrView(text: DuelCodec.encode(code), label: l.duelQrInvite),
          const SizedBox(height: SudokuTokens.space3),
          _Send(
            label: l.duelSend,
            message: duelMessage(context, duel, code),
            primary: false,
          ),
          const SizedBox(height: SudokuTokens.space4),
        ],
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, text) in [
                l.duelWhenToPlay,
                l.duelRuleHints,
                l.duelRuleOnce,
                l.duelRuleLimit,
              ].indexed) ...[
                if (i > 0) const SizedBox(height: SudokuTokens.space3),
                Text(text, style: SudokuTokens.body.copyWith(color: t.ink)),
              ],
            ],
          ),
        ),
        if (duel.score != (mine: 0, theirs: 0)) _Score(duel.score),
        const SizedBox(height: SudokuTokens.space6),
        PrimaryButton(
          key: DuelPage.readyKey,
          label: l.duelReady,
          onPressed: _starting ? null : _start,
        ),
      ],
    );
  }
}

/// O duelo está em andamento: só se chega aqui se algo falhou no caminho.
class _Playing extends StatelessWidget {
  const new({required this.book, required this.duel});

  final DuelBook book;
  final Duel duel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final level = difficultyLabel(context, duel.level);
    return _Page(
      title: l.duelLevel(level),
      children: [
        if (DuelActions.inviteOf(book, duel.id) case final DuelRematch code
            when duel.theirs == null) ...[
          QrView(text: DuelCodec.encode(code), label: l.duelQrInvite),
          const SizedBox(height: SudokuTokens.space4),
        ],
        NoteCard('${l.duelInProgress}. ${l.duelClockRunning(level)}.'),
        const SizedBox(height: SudokuTokens.space6),
        PrimaryButton(
          label: l.continueGame,
          onPressed: () => context.go(Routes.duelGame(duel.id)),
        ),
        const SizedBox(height: SudokuTokens.space2),
        _SendRematch(book: book, duel: duel),
      ],
    );
  }
}

class _Result extends ConsumerStatefulWidget {
  const new({required this.book, required this.duel, super.key});

  final DuelBook book;
  final Duel duel;

  @override
  ConsumerState<_Result> createState() => _ResultState();
}

class _ResultState extends ConsumerState<_Result> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _announce();
      if (widget.duel.unseen) {
        unawaited(
          ref.read(duelControllerProvider.notifier).seen(widget.duel.id),
        );
      }
    });
  }

  @override
  void didUpdateWidget(_Result oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Chegou o resultado da outra pessoa com esta tela aberta.
    if (oldWidget.duel.outcome != widget.duel.outcome) _announce();
  }

  /// O leitor de tela não muda de foco sozinho ao trocar de rota (QA-01).
  void _announce() => unawaited(
    SemanticsService.sendAnnouncement(
      View.of(context),
      _headline(AppLocalizations.of(context), widget.duel),
      Directionality.of(context),
    ),
  );

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rematch() async {
    final result = await ref
        .read(duelControllerProvider.notifier)
        .rematch(widget.duel.id);
    if (!mounted) return;
    if (result case Ok(value: final id)) {
      context.go(Routes.duelPage(id));
    } else {
      showDuelNotice(context, AppLocalizations.of(context).generationFailed);
    }
  }

  static String _headline(AppLocalizations l, Duel duel) =>
      switch (duel.outcome) {
        DuelOutcome.won => l.duelYouWon,
        DuelOutcome.lost => l.duelOtherWon,
        DuelOutcome.draw => l.duelDraw,
        DuelOutcome.nobodyFinished => l.duelNobody,
        null when duel.mine!.gaveUp => l.duelYouGaveUp,
        null => formatElapsed(duel.mine!.time),
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final duel = widget.duel;
    final mine = duel.mine!;
    final theirs = duel.theirs;
    final next = widget.book.rematchOf(duel.id);
    final send = _Send(
      label: l.duelSendResult,
      message: duelMessage(context, duel, duel.report!),
      primary: theirs == null,
    );
    final qr = QrView(
      text: DuelCodec.encode(duel.report!),
      label: l.duelQrResult,
    );
    return _Page(
      title: l.duelLevel(difficultyLabel(context, duel.level)),
      children: [
        const SizedBox(height: SudokuTokens.space4),
        Semantics(
          header: true,
          child: Text(
            _headline(l, duel),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 30,
              height: 38 / 30,
              fontWeight: FontWeight.w600,
              color: t.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (mine.gaveUp && mine.time == Duel.limit)
          Padding(
            padding: const EdgeInsets.only(top: SudokuTokens.space2),
            child: Text(
              l.duelExpired,
              textAlign: TextAlign.center,
              style: SudokuTokens.body.copyWith(color: t.inkMuted),
            ),
          ),
        const SizedBox(height: SudokuTokens.space6),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Person(name: l.duelYou, result: mine),
              if (theirs != null) ...[
                Divider(height: 24, color: t.lineSoft),
                _Person(name: l.duelOther, result: theirs),
              ],
            ],
          ),
        ),
        if (duel.scoreAfter != (mine: 0, theirs: 0) && theirs != null)
          _Score(duel.scoreAfter),
        const SizedBox(height: SudokuTokens.space6),
        if (theirs == null) ...[
          Text(
            l.duelSendHelp,
            textAlign: TextAlign.center,
            style: SudokuTokens.body.copyWith(color: t.inkMuted),
          ),
          const SizedBox(height: SudokuTokens.space4),
          qr,
          const SizedBox(height: SudokuTokens.space4),
          send,
          _SendRematch(book: widget.book, duel: duel),
          const SizedBox(height: SudokuTokens.space2),
          GhostButton(
            key: DuelPage.scanKey,
            label: l.duelScan,
            onPressed: _busy
                ? null
                : () => _run(() => scanDuelCode(context, ref)),
          ),
          const SizedBox(height: SudokuTokens.space2),
          GhostButton(
            key: DuelPage.pasteKey,
            label: l.duelPaste,
            onPressed: _busy
                ? null
                : () => _run(() => pasteDuelCode(context, ref)),
          ),
        ] else ...[
          PrimaryButton(
            key: DuelPage.rematchKey,
            label: next == null ? l.duelRematch : l.duelOpenRematch,
            onPressed: _busy
                ? null
                : next == null
                ? () => _run(_rematch)
                : () => context.go(Routes.duelPage(next.id)),
          ),
          const SizedBox(height: SudokuTokens.space4),
          qr,
          const SizedBox(height: SudokuTokens.space4),
          send,
        ],
        const SizedBox(height: SudokuTokens.space2),
        GhostButton(
          key: DuelPage.homeKey,
          label: l.backToHome,
          onPressed: () => context.go(Routes.home),
        ),
      ],
    );
  }
}

/// Uma pessoa, o tempo e os erros dela, lidos de uma vez.
class _Person extends StatelessWidget {
  const new({required this.name, required this.result});

  final String name;
  final DuelResult result;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: SudokuTokens.body.copyWith(color: t.inkMuted)),
          Text(
            [
              if (result.gaveUp) l.duelGaveUp else formatElapsed(result.time),
              l.mistakesCount(result.mistakes),
              if (result.approximate && !result.gaveUp) l.duelApproximate,
            ].join(' · '),
            style: SudokuTokens.button.copyWith(
              color: t.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _Score extends StatelessWidget {
  const new(this.score);

  final DuelScore score;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: SudokuTokens.space4),
    child: Text(
      AppLocalizations.of(context).duelScore(score.mine, score.theirs),
      textAlign: TextAlign.center,
      style: SudokuTokens.button.copyWith(color: SudokuTokens.of(context).ink),
    ),
  );
}

/// "Enviar" e "Copiar" para a mesma mensagem.
class _Send extends ConsumerWidget {
  const new({
    required this.label,
    required this.message,
    required this.primary,
  });

  final String label;
  final String message;
  final bool primary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void send() => unawaited(shareDuelMessage(context, ref, message));
    return Column(
      children: [
        if (primary)
          PrimaryButton(key: DuelPage.sendKey, label: label, onPressed: send)
        else
          _OutlineButton(key: DuelPage.sendKey, label: label, onPressed: send),
        const SizedBox(height: SudokuTokens.space2),
        GhostButton(
          key: DuelPage.copyKey,
          label: AppLocalizations.of(context).duelCopy,
          onPressed: () => unawaited(copyDuelMessage(context, message)),
        ),
      ],
    );
  }
}

/// O código de uma revanche já começada. A outra pessoa pode ter criado a dela
/// e ainda precisar deste.
class _SendRematch extends ConsumerWidget {
  const new({required this.book, required this.duel});

  final DuelBook book;
  final Duel duel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = DuelActions.inviteOf(book, duel.id);
    if (code is! DuelRematch || duel.theirs != null) {
      return const SizedBox.shrink();
    }
    return GhostButton(
      key: DuelPage.sendRematchKey,
      label: AppLocalizations.of(context).duelSendRematch,
      onPressed: () => unawaited(
        shareDuelMessage(context, ref, duelMessage(context, duel, code)),
      ),
    );
  }
}

/// Entre o principal e o sem fundo: "Pronto" continua sendo o principal.
class _OutlineButton extends StatelessWidget {
  const new({required this.label, required this.onPressed, super.key});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: SudokuTokens.of(context).surface,
      borderRadius: BorderRadius.circular(SudokuTokens.radiusMd),
    ),
    child: GhostButton(label: label, onPressed: onPressed),
  );
}
