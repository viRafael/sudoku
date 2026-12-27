import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/duel_controller.dart';
import 'package:sudoku/presentation/duel_text.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';
import 'package:sudoku/presentation/widgets/confirm_dialog.dart';
import 'package:sudoku/presentation/widgets/note_card.dart';

/// Criar um convite, colar um código e voltar ao que ficou pela metade.
///
/// Um duelo com os dois resultados sai daqui: não há histórico.
class DuelScreen extends ConsumerStatefulWidget {
  const new({super.key});

  static const scanKey = Key('duel-scan');
  static const pasteKey = Key('duel-paste');
  static Key createKey(Difficulty d) => Key('duel-create-${d.name}');
  static Key duelKey(String id) => Key('duel-$id');
  static Key removeKey(String id) => Key('duel-remove-$id');

  @override
  ConsumerState<DuelScreen> createState() => _DuelScreenState();
}

class _DuelScreenState extends ConsumerState<DuelScreen> {
  bool _busy = false;
  bool _acknowledged = false;

  /// Uma ação por vez: dois toques não criam dois convites.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create(Difficulty level) async {
    final result = await ref
        .read(duelControllerProvider.notifier)
        .create(level);
    if (!mounted) return;
    if (result case Ok(value: final id)) {
      context.go(Routes.duelPage(id));
    } else {
      showDuelNotice(context, AppLocalizations.of(context).generationFailed);
    }
  }

  Future<void> _remove(Duel duel) async {
    final l = AppLocalizations.of(context);
    final ok = await confirmAction(
      context,
      title: l.duelRemoveTitle,
      body: l.duelRemoveBody,
      confirm: l.duelRemove,
    );
    if (ok && mounted) {
      await ref.read(duelControllerProvider.notifier).hide(duel.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final result = ref.watch(duelControllerProvider).value;
    final book = result?.valueOrNull ?? DuelBook();
    if (book.restarted && !_acknowledged) {
      _acknowledged = true;
      unawaited(ref.read(duelControllerProvider.notifier).acknowledgeRestart());
    }
    final shown = [
      for (final duel in book.duels.reversed)
        if (!duel.hidden) duel,
    ];
    List<Duel> where(bool Function(Duel) test) => shown.where(test).toList();
    final sections = [
      (l.duelInProgress, where((d) => d.state == DuelState.playing)),
      (l.duelEnded, where((d) => d.unseen)),
      (l.duelInvites, where((d) => d.state == DuelState.ready)),
      (
        l.duelWaiting,
        where((d) => d.mine != null && d.theirs == null && !d.unseen),
      ),
    ];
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
              title: Semantics(header: true, child: Text(l.duel)),
            ),
            const SizedBox(height: SudokuTokens.space3),
            if (result is Err) ...[
              NoteCard(l.duelUnavailable),
              const SizedBox(height: SudokuTokens.space4),
            ],
            if (book.restarted) ...[
              NoteCard(l.duelRestarted),
              const SizedBox(height: SudokuTokens.space4),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                l.duelIntro,
                style: SudokuTokens.body.copyWith(color: t.inkMuted),
              ),
            ),
            const SizedBox(height: SudokuTokens.space6),
            _Header(l.duelCreate),
            _LevelGrid(onSelect: _busy ? null : (d) => _run(() => _create(d))),
            const SizedBox(height: SudokuTokens.space6),
            _Header(l.duelGotCode),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text(
                l.duelPasteHelp,
                style: SudokuTokens.caption.copyWith(color: t.inkMuted),
              ),
            ),
            PrimaryButton(
              key: DuelScreen.scanKey,
              label: l.duelScan,
              onPressed: _busy
                  ? null
                  : () => _run(() => scanDuelCode(context, ref)),
            ),
            const SizedBox(height: SudokuTokens.space2),
            GhostButton(
              key: DuelScreen.pasteKey,
              label: l.duelPaste,
              onPressed: _busy
                  ? null
                  : () => _run(() => pasteDuelCode(context, ref)),
            ),
            for (final (title, duels) in sections)
              if (duels.isNotEmpty) ...[
                const SizedBox(height: SudokuTokens.space6),
                _Header(title),
                Material(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(SudokuTokens.radiusLg),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final (i, duel) in duels.indexed) ...[
                        if (i > 0) Divider(height: 1, color: t.lineSoft),
                        _DuelRow(
                          duel: duel,
                          onRemove: duel.state == DuelState.playing
                              ? null
                              : () => _remove(duel),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 18,
          height: 24 / 18,
          fontWeight: FontWeight.w600,
          color: SudokuTokens.of(context).ink,
        ),
      ),
    ),
  );
}

/// Os quatro níveis, dois por linha ou, com a fonte ampliada, um por linha.
class _LevelGrid extends StatelessWidget {
  const new({required this.onSelect});

  final ValueChanged<Difficulty>? onSelect;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    final columns = MediaQuery.textScalerOf(context).scale(16) > 20 ? 1 : 2;
    const levels = Difficulty.values;
    return Column(
      children: [
        for (var i = 0; i < levels.length; i += columns) ...[
          if (i > 0) const SizedBox(height: SudokuTokens.space2),
          Row(
            children: [
              for (final (j, d) in levels.skip(i).take(columns).indexed) ...[
                if (j > 0) const SizedBox(width: SudokuTokens.space2),
                Expanded(
                  child: TextButton(
                    key: DuelScreen.createKey(d),
                    onPressed: onSelect == null ? null : () => onSelect!(d),
                    style: TextButton.styleFrom(
                      backgroundColor: t.surface,
                      foregroundColor: t.ink,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          SudokuTokens.radiusLg,
                        ),
                      ),
                    ),
                    child: Text(
                      difficultyLabel(context, d),
                      style: SudokuTokens.button.copyWith(color: t.ink),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _DuelRow extends StatelessWidget {
  const new({required this.duel, required this.onRemove});

  final Duel duel;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final mine = duel.mine;
    return Row(
      children: [
        Expanded(
          child: MergeSemantics(
            child: Semantics(
              button: true,
              child: InkWell(
                key: DuelScreen.duelKey(duel.id),
                onTap: () => context.go(
                  duel.state == DuelState.playing
                      ? Routes.duelGame(duel.id)
                      : Routes.duelPage(duel.id),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                    child: Row(
                      children: [
                        // Com a fonte muito ampliada, o tempo desce para a
                        // linha de baixo.
                        Expanded(
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: SudokuTokens.space3,
                            children: [
                              Text(
                                difficultyLabel(context, duel.level),
                                style: SudokuTokens.button.copyWith(
                                  color: t.ink,
                                ),
                              ),
                              if (mine != null)
                                Text(
                                  mine.gaveUp
                                      ? l.duelGaveUp
                                      : formatElapsed(mine.time),
                                  style: SudokuTokens.body.copyWith(
                                    color: t.inkMuted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: SudokuTokens.space2),
                        Icon(Icons.chevron_right, size: 20, color: t.inkMuted),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (onRemove != null)
          IconAction(
            key: DuelScreen.removeKey(duel.id),
            icon: Icons.close,
            size: 20,
            tooltip: l.duelRemove,
            onPressed: onRemove,
          ),
      ],
    );
  }
}
