import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/duel_controller.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';
import 'package:sudoku/presentation/widgets/confirm_dialog.dart';

/// Tela inicial: os quatro níveis no fundo da tela e, se houver partida salva,
/// "Continuar" no alto.
class HomeScreen extends ConsumerStatefulWidget {
  const new({super.key});

  static const continueKey = Key('home-continue');
  static const settingsKey = Key('home-settings');
  static const statsKey = Key('home-stats');
  static const dailyKey = Key('home-daily');
  static const duelKey = Key('home-duel');
  static const continueDuelKey = Key('home-continue-duel');
  static Key levelKey(Difficulty d) => Key('level-${d.name}');

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  /// Bloco dos níveis, no fundo da tela.
  final GlobalKey _levelsKey = GlobalKey();
  bool _starting = false;

  /// Nível sendo gerado e se a geração já passou de 150 ms: só então a linha
  /// mostra um indicador, para não piscar nas gerações rápidas (DS-04).
  Difficulty? _startingLevel;
  bool _slow = false;
  Timer? _slowTimer;

  /// O primeiro quadro já saiu: só então os duelos são lidos, para não atrasar
  /// a abertura do app.
  bool _drawn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _drawn = true);
    });
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  GameController get _controller => ref.read(gameControllerProvider.notifier);

  Future<void> _startLevel(Difficulty d) async {
    if (_starting) return;
    final state = ref.read(gameControllerProvider);
    if (_controller.hasActiveGame && state != null) {
      final ok = await confirmDiscard(
        context,
        level: difficultyLabel(context, state.session.difficulty),
        time: formatElapsed(_controller.elapsed),
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _starting = true;
      _startingLevel = d;
    });
    _slowTimer = Timer(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _slow = true);
    });
    final started = await _controller.startNew(d);
    _slowTimer?.cancel();
    if (!mounted) return;
    setState(() {
      _starting = false;
      _startingLevel = null;
      _slow = false;
    });
    if (started) {
      context.go(Routes.game);
    } else {
      final l = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l.generationFailed),
          margin: _aboveLevels(),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(
            label: l.tryAgain,
            onPressed: () => _startLevel(d),
          ),
        ),
      );
    }
  }

  /// Margem que põe o aviso logo acima dos níveis, sem cobri-los. `null`
  /// (posição padrão) se não houver espaço ali.
  EdgeInsets? _aboveLevels() {
    final box = _levelsKey.currentContext?.findRenderObject();
    if (box is! RenderBox) return null;
    final top = box.localToGlobal(Offset.zero).dy;
    final minRoom = MediaQuery.textScalerOf(context).scale(120);
    if (top < minRoom) return null;
    final bottom =
        MediaQuery.sizeOf(context).height -
        MediaQuery.viewPaddingOf(context).bottom -
        top;
    return EdgeInsets.fromLTRB(16, 8, 16, bottom + SudokuTokens.space3);
  }

  void _continue() {
    _controller.resume();
    context.go(Routes.game);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final state = ref.watch(gameControllerProvider);
    final active = state != null && !state.session.isCompleted;
    final duel = _drawn
        ? ref.watch(duelControllerProvider).value?.valueOrNull?.playing
        : null;

    return Scaffold(
      body: SafeArea(
        // Título e "Continuar" no alto; os níveis colados no fundo, perto do
        // polegar. Se não couber tudo (fonte ampliada), a tela rola.
        child: CustomScrollView(
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TopBar(
                      leading: Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          l.appTitle,
                          style: TextStyle(
                            fontSize: 18,
                            height: 24 / 18,
                            fontWeight: FontWeight.w600,
                            color: t.ink,
                          ),
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconAction(
                            key: HomeScreen.statsKey,
                            icon: Icons.bar_chart,
                            tooltip: l.stats,
                            onPressed: () => context.push(Routes.stats),
                          ),
                          IconAction(
                            key: HomeScreen.settingsKey,
                            icon: Icons.settings_outlined,
                            tooltip: l.settings,
                            onPressed: () => context.push(Routes.settings),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: SudokuTokens.space3),
                    if (active) ...[
                      _ResumeCard(
                        title: l.gameInProgress,
                        summary: l.resumeSummary(
                          difficultyLabel(context, state.session.difficulty),
                          formatElapsed(_controller.elapsed),
                        ),
                        buttonKey: HomeScreen.continueKey,
                        onContinue: _starting ? null : _continue,
                      ),
                      const SizedBox(height: SudokuTokens.space3),
                    ],
                    if (duel case Duel(:final id, :final level)) ...[
                      _ResumeCard(
                        title: l.duelInProgress,
                        summary: l.duelClockRunning(
                          difficultyLabel(context, level),
                        ),
                        buttonKey: HomeScreen.continueDuelKey,
                        onContinue: _starting
                            ? null
                            : () => context.go(Routes.duelGame(id)),
                      ),
                      const SizedBox(height: SudokuTokens.space3),
                    ],
                    const Spacer(),
                    Column(
                      key: _levelsKey,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Modes(
                          children: [
                            _ModeButton(
                              key: HomeScreen.dailyKey,
                              icon: Icons.calendar_today_outlined,
                              label: l.dailyChallenge,
                              onPressed: _starting
                                  ? null
                                  : () => context.go(Routes.daily),
                            ),
                            _ModeButton(
                              key: HomeScreen.duelKey,
                              icon: Icons.people_outline,
                              label: l.duel,
                              onPressed: _starting
                                  ? null
                                  : () => context.go(Routes.duels),
                            ),
                          ],
                        ),
                        const SizedBox(height: SudokuTokens.space3),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                          // Título de seção para o leitor de tela (QA-13).
                          child: Semantics(
                            header: true,
                            child: Text(
                              l.difficulty,
                              style: TextStyle(
                                fontSize: 18,
                                height: 24 / 18,
                                fontWeight: FontWeight.w600,
                                color: t.ink,
                              ),
                            ),
                          ),
                        ),
                        if (!active)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                            child: Text(
                              l.chooseLevel,
                              style: SudokuTokens.caption.copyWith(
                                color: t.inkMuted,
                              ),
                            ),
                          ),
                        const SizedBox(height: SudokuTokens.space3),
                        _LevelList(
                          busy: _starting,
                          loading: _slow ? _startingLevel : null,
                          onSelect: _startLevel,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ResumeCard extends StatelessWidget {
  const new({
    required this.title,
    required this.summary,
    required this.buttonKey,
    required this.onContinue,
  });

  final String title;
  final String summary;
  final Key buttonKey;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final stacked = MediaQuery.textScalerOf(context).scale(16) > 24;
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(SudokuTokens.radiusLg),
      ),
      child: Flex(
        // Com a fonte do sistema muito ampliada, o botão desce para baixo
        // do resumo em vez de espremê-lo.
        direction: stacked ? Axis.vertical : Axis.horizontal,
        crossAxisAlignment: stacked
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.center,
        children: [
          _expandedUnless(
            stacked: stacked,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: SudokuTokens.caption.copyWith(color: t.inkMuted),
                ),
                Text(
                  summary,
                  style: TextStyle(
                    fontSize: 16,
                    height: 22 / 16,
                    fontWeight: FontWeight.w600,
                    color: t.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(
            width: SudokuTokens.space3,
            height: SudokuTokens.space3,
          ),
          PrimaryButton(
            key: buttonKey,
            label: l.continueGame,
            expand: false,
            onPressed: onContinue,
          ),
        ],
      ),
    );
  }
}

/// Os outros modos lado a lado ou, com a fonte ampliada, um embaixo do outro.
class _Modes extends StatelessWidget {
  const new({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final stacked = MediaQuery.textScalerOf(context).scale(16) > 20;
    return Flex(
      direction: stacked ? Axis.vertical : Axis.horizontal,
      crossAxisAlignment: stacked
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.center,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0)
            const SizedBox(
              width: SudokuTokens.space2,
              height: SudokuTokens.space2,
            ),
          _expandedUnless(stacked: stacked, child: child),
        ],
      ],
    );
  }
}

/// Entrada de outro modo de jogo, mais discreta que os níveis.
class _ModeButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: t.surface,
        foregroundColor: t.ink,
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SudokuTokens.radiusLg),
        ),
      ),
      icon: Icon(icon, size: 20, color: t.inkMuted),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, style: SudokuTokens.button.copyWith(color: t.ink)),
      ),
    );
  }
}

class _LevelList extends StatelessWidget {
  const new({required this.busy, required this.onSelect, this.loading});

  final bool busy;

  /// Nível cuja partida está sendo gerada.
  final Difficulty? loading;
  final ValueChanged<Difficulty> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    const levels = Difficulty.values;
    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(SudokuTokens.radiusLg),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < levels.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: t.lineSoft),
            InkWell(
              key: HomeScreen.levelKey(levels[i]),
              onTap: busy ? null : () => onSelect(levels[i]),
              child: SizedBox(
                height: 60,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      _LevelDots(filled: i + 1, total: levels.length),
                      const SizedBox(width: SudokuTokens.space3),
                      Expanded(
                        child: Text(
                          difficultyLabel(context, levels[i]),
                          style: SudokuTokens.button.copyWith(color: t.ink),
                        ),
                      ),
                      if (loading == levels[i])
                        SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: t.inkMuted,
                          ),
                        )
                      else
                        Icon(Icons.chevron_right, size: 20, color: t.inkMuted),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Indicador de nível: pontos cheios até o nível escolhido.
class _LevelDots extends StatelessWidget {
  const new({required this.filled, required this.total});

  final int filled;
  final int total;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    return ExcludeSemantics(
      child: SizedBox(
        width: 24,
        height: 24,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < total; i++)
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i < filled ? t.ink : t.lineSoft,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _expandedUnless({required bool stacked, required Widget child}) =>
    stacked ? child : Expanded(child: child);
