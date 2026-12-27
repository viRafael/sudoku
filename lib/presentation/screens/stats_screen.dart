import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/usecases/open_stats.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';
import 'package:sudoku/presentation/widgets/note_card.dart';

/// Lidas a cada vez que a tela abre, nunca antes: não atrasam a abertura do
/// app.
final FutureProvider<Result<GameStats>> statsProvider =
    FutureProvider.autoDispose(
      (ref) => OpenStats(ref.watch(statsRepositoryProvider))(),
    );

/// As dos outros modos que já têm partidas, na ordem deles. Um arquivo ilegível
/// some da lista: não atrapalha as do clássico.
final FutureProvider<Map<GameMode, GameStats>> modeStatsProvider =
    FutureProvider.autoDispose((ref) async {
      final modes = ref.watch(modeRepositoryProvider);
      final all = <GameMode, GameStats>{};
      for (final mode in GameMode.values) {
        final repository = modes.statsOf(mode);
        if (repository == null) continue;
        final stats = (await OpenStats(repository)()).valueOrNull;
        if (stats != null && !stats.isEmpty) all[mode] = stats;
      }
      return all;
    });

/// Totais por nível, em blocos: cabem com a fonte ampliada e são lidos em ordem
/// pelo leitor de tela. Sem gráficos nem comparações (RF14, RF18).
class StatsScreen extends ConsumerWidget {
  const new({super.key});

  static const duelsKey = Key('stats-duels');
  static Key levelKey(Difficulty d) => Key('stats-${d.name}');
  static Key modeKey(GameMode m, Difficulty d) =>
      Key('stats-${m.name}-${d.name}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    // A leitura leva poucos milissegundos: sem indicador, que só piscaria.
    final result = ref.watch(statsProvider).value;
    final modes = ref.watch(modeStatsProvider).value ?? const {};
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
              title: Semantics(header: true, child: Text(l.stats)),
            ),
            const SizedBox(height: 20),
            ...switch (result) {
              null => const [],
              Err() => [NoteCard(l.statsUnavailable)],
              Ok(value: final stats) => [
                if (stats.restarted) ...[
                  NoteCard(l.statsRestarted),
                  const SizedBox(height: 20),
                ],
                if (stats.isEmpty)
                  NoteCard(l.statsEmpty)
                else ...[
                  for (final d in Difficulty.values) ...[
                    _Level(key: levelKey(d), level: d, stats: stats[d]),
                    const SizedBox(height: 20),
                  ],
                  if (!stats.duels.isEmpty) ...[
                    _Duels(key: duelsKey, stats: stats.duels),
                    const SizedBox(height: 20),
                  ],
                ],
              ],
            },
            for (final MapEntry(key: mode, value: stats) in modes.entries) ...[
              const SizedBox(height: SudokuTokens.space2),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Semantics(
                  header: true,
                  child: Text(
                    l.modeName(mode.name),
                    style: SudokuTokens.title.copyWith(
                      color: SudokuTokens.of(context).ink,
                    ),
                  ),
                ),
              ),
              for (final d in mode.levels) ...[
                _Level(key: modeKey(mode, d), level: d, stats: stats[d]),
                const SizedBox(height: 20),
              ],
            ],
            if (modes.isNotEmpty || !(result?.valueOrNull?.isEmpty ?? true))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _Caption(l.statsTimesNote),
              ),
          ],
        ),
      ),
    );
  }
}

class _Level extends StatelessWidget {
  const new({required this.level, required this.stats, super.key});

  final Difficulty level;
  final LevelStats stats;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final best = stats.best;
    final average = stats.average;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Semantics(
            header: true,
            child: Text(
              difficultyLabel(context, level),
              style: SudokuTokens.caption.copyWith(color: t.inkMuted),
            ),
          ),
        ),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (stats.completed == 0)
                _Caption(l.statsLevelEmpty)
              else ...[
                _Row(label: l.statsCompleted, value: '${stats.completed}'),
                if (best == null || average == null)
                  _Caption(l.statsOnlyHints)
                else ...[
                  _Row(label: l.statsBest, value: formatElapsed(best)),
                  _Row(label: l.statsAverage, value: formatElapsed(average)),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Totais dos duelos. O melhor tempo é por nível, e só dos já jogados: um
/// número só misturaria níveis diferentes.
class _Duels extends StatelessWidget {
  const new({required this.stats, super.key});

  final DuelStats stats;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Semantics(
            header: true,
            child: Text(
              l.statsDuels,
              style: SudokuTokens.caption.copyWith(
                color: SudokuTokens.of(context).inkMuted,
              ),
            ),
          ),
        ),
        SurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Row(label: l.statsDuelsWon, value: '${stats.won}'),
              _Row(label: l.statsDuelsLosses, value: '${stats.lost}'),
              for (final d in Difficulty.values)
                if (stats.best[d] case final best?)
                  _Row(
                    label: l.statsDuelBest(difficultyLabel(context, d)),
                    value: formatElapsed(best),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Uma linha "rótulo, valor", lida de uma vez pelo leitor de tela.
class _Row extends StatelessWidget {
  const new({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: SudokuTokens.body.copyWith(color: t.inkMuted),
              ),
            ),
            const SizedBox(width: SudokuTokens.space4),
            Text(
              value,
              style: SudokuTokens.body.copyWith(
                color: t.ink,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Text(
      text,
      style: SudokuTokens.caption.copyWith(
        color: SudokuTokens.of(context).inkMuted,
      ),
    ),
  );
}
