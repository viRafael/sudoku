import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/usecases/duel_actions.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/duel_clock.dart';
import 'package:sudoku/presentation/controllers/duel_controller.dart';
import 'package:sudoku/presentation/controllers/game_place.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';
import 'package:sudoku/presentation/widgets/duel_warning.dart';

/// O duelo em andamento [id]: a contagem regressiva e depois a partida em
/// [child], separada das outras e com o tempo do relógio do aparelho.
///
/// O tabuleiro só existe na árvore depois da contagem.
class DuelGameScope extends ConsumerStatefulWidget {
  const new({required this.id, required this.child, super.key});

  static const countdownKey = Key('duel-countdown');

  final String id;
  final Widget child;

  @override
  ConsumerState<DuelGameScope> createState() => _DuelGameScopeState();
}

class _DuelGameScopeState extends ConsumerState<DuelGameScope> {
  late final DuelClock _clock = DuelClock(ref.read(clockProvider));
  late final AppLifecycleListener _lifecycle;
  OpenedDuel? _opened;
  bool _failed = false;

  /// Próximo segundo da contagem ou, com a partida aberta, o fim do prazo.
  Timer? _next;

  DuelController get _duels => ref.read(duelControllerProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Fora da tela, o relógio do app pode ter parado.
    _lifecycle = AppLifecycleListener(onShow: () => unawaited(_sync()));
    unawaited(_open());
  }

  @override
  void dispose() {
    _next?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final result = await _duels.resume(widget.id);
    if (!mounted) return;
    switch (result) {
      case Ok(value: final opened?):
        _clock.sync(opened.elapsed);
        setState(() => _opened = opened);
        _wait();
      case Ok():
        _close();
      case Err(:final error):
        developer.log('duelo não abriu', name: 'sudoku.duel', error: error);
        setState(() => _failed = true);
    }
  }

  /// O duelo já terminou: mostra o resultado.
  void _close() => context.go(Routes.duelPage(widget.id));

  Future<void> _sync() async {
    if (_opened == null) return;
    final Duration? elapsed;
    try {
      elapsed = await _duels.elapsed(widget.id);
    } on Object catch (e) {
      developer.log('relógio falhou', name: 'sudoku.duel', error: e);
      return;
    }
    if (!mounted) return;
    if (elapsed == null) return _close();
    _clock.sync(elapsed);
    setState(() {});
    _wait();
  }

  void _wait() {
    _next?.cancel();
    final now = _clock.now();
    if (now.isNegative) {
      // Até a próxima troca de número: 3, 2, 1, início.
      final rest = now.abs() - Duration(seconds: _seconds - 1);
      _next = Timer(rest, () {
        if (!mounted) return;
        setState(() {});
        _wait();
      });
    } else {
      final rest = Duel.limit - now;
      _next = Timer(rest.isNegative ? Duration.zero : rest, () async {
        await _duels.refresh();
        // Quem decide é o relógio do aparelho: se ainda falta um pouco, espera
        // de novo.
        if (mounted) await _sync();
      });
    }
  }

  /// Quantos segundos faltam, arredondados para cima.
  int get _seconds =>
      (_clock.now().abs().inMicroseconds / Duration.microsecondsPerSecond)
          .ceil();

  void _leave() {
    warnClockRunning(context);
    context.go(Routes.home);
  }

  @override
  Widget build(BuildContext context) {
    final opened = _opened;
    if (_failed) return _Failed(onRetry: _retry);
    if (opened == null) return const Scaffold(body: SizedBox.shrink());
    if (_clock.now().isNegative) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: _Countdown(
          seconds: _seconds,
          level: difficultyLabel(context, opened.duel.level),
        ),
      );
    }
    return GameScope(
      place: GamePlace.duel(widget.id),
      games: TimedDuelGame(
        ref.read(duelRepositoryProvider),
        ref.read(bootClockProvider),
        widget.id,
      ),
      session: opened.session,
      clock: _clock,
      child: widget.child,
    );
  }

  void _retry() {
    setState(() => _failed = false);
    unawaited(_open());
  }
}

class _Countdown extends StatefulWidget {
  const new({required this.seconds, required this.level});

  final int seconds;
  final String level;

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _announce());
  }

  @override
  void didUpdateWidget(_Countdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seconds != widget.seconds) _announce();
  }

  void _announce() {
    if (!mounted) return;
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        AppLocalizations.of(context).duelCountdown(widget.seconds),
        Directionality.of(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final number = Text(
      '${widget.seconds}',
      key: ValueKey(widget.seconds),
      style: TextStyle(
        fontSize: 96,
        height: 1.1,
        fontWeight: FontWeight.w600,
        color: t.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Semantics(
            key: DuelGameScope.countdownKey,
            label:
                '${l.duelLevel(widget.level)}. '
                '${l.duelCountdown(widget.seconds)}',
            excludeSemantics: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.5,
                  child: MediaQuery.disableAnimationsOf(context)
                      ? number
                      : AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: number,
                        ),
                ),
                const SizedBox(height: SudokuTokens.space4),
                Text(
                  l.duelLevel(widget.level),
                  textAlign: TextAlign.center,
                  style: SudokuTokens.title.copyWith(color: t.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l.duelFailed,
                  textAlign: TextAlign.center,
                  style: SudokuTokens.body.copyWith(
                    color: SudokuTokens.of(context).ink,
                  ),
                ),
                const SizedBox(height: SudokuTokens.space4),
                PrimaryButton(label: l.tryAgain, onPressed: onRetry),
                const SizedBox(height: SudokuTokens.space2),
                GhostButton(
                  label: l.backToHome,
                  onPressed: () => context.go(Routes.home),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
