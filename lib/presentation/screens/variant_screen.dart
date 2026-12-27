import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/screens/modes_screen.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/menu_card.dart';
import 'package:sudoku/presentation/widgets/note_card.dart';

/// Regra e níveis de um modo com outro tabuleiro: o mini ou a diagonal.
class VariantScreen extends ConsumerStatefulWidget {
  const new({required this.mode, super.key});

  static Key levelKey(Difficulty d) => Key('variant-${d.name}');

  final GameMode mode;

  @override
  ConsumerState<VariantScreen> createState() => _VariantScreenState();
}

class _VariantScreenState extends ConsumerState<VariantScreen> {
  Difficulty? _starting;

  Future<void> _start(Difficulty level) async {
    if (_starting != null) return;
    setState(() => _starting = level);
    final mode = widget.mode;
    await startModeGame(
      context,
      ref,
      mode: mode,
      generator: ref.read(modePuzzlesProvider).variant(mode.variant),
      level: level,
    );
    if (mounted) setState(() => _starting = null);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final mode = widget.mode;
    return ModePageFrame(
      title: l.modeName(mode.name),
      onBack: () => context.go(Routes.modes),
      children: [
        ModeResumeCard(mode),
        NoteCard(l.modeRules(mode.name)),
        const SizedBox(height: SudokuTokens.space4),
        MenuCard(
          items: [
            for (final d in mode.levels)
              MenuItem(
                key: VariantScreen.levelKey(d),
                title: difficultyLabel(context, d),
                busy: _starting == d,
                onTap: () => _start(d),
              ),
          ],
        ),
      ],
    );
  }
}
