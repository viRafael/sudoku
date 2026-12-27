import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';
import 'package:sudoku/domain/usecases/start_new_game.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/mode_providers.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';
import 'package:sudoku/presentation/widgets/confirm_dialog.dart';
import 'package:sudoku/presentation/widgets/menu_card.dart';
import 'package:sudoku/presentation/widgets/resume_card.dart';

/// "Outros modos": o que há além do clássico.
class ModesScreen extends StatelessWidget {
  const new({super.key});

  static Key modeKey(GameMode m) => Key('mode-${m.name}');

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ModePageFrame(
      title: l.otherModes,
      onBack: () => context.go(Routes.home),
      children: [
        MenuCard(
          items: [
            for (final mode in GameMode.values)
              MenuItem(
                key: modeKey(mode),
                title: l.modeName(mode.name),
                subtitle: l.modeAbout(mode.name),
                onTap: () => context.go(Routes.modePage(mode)),
              ),
          ],
        ),
        const SizedBox(height: SudokuTokens.space3),
        ModeCaption(l.modesHelp),
      ],
    );
  }
}

/// Barra com "voltar" e o conteúdo, que rola se não couber.
class ModePageFrame extends StatelessWidget {
  const new({
    required this.title,
    required this.onBack,
    required this.children,
    super.key,
  });

  final String title;
  final VoidCallback onBack;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TopBar(
              leading: IconAction(
                icon: Icons.arrow_back,
                size: 20,
                tooltip: AppLocalizations.of(context).back,
                onPressed: onBack,
              ),
              title: Semantics(
                header: true,
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(title)),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: children,
            ),
          ),
        ],
      ),
    ),
  );
}

/// Texto curto de apoio, alinhado ao dos blocos.
class ModeCaption extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Text(
      text,
      style: SudokuTokens.caption.copyWith(
        color: SudokuTokens.of(context).inkMuted,
      ),
    ),
  );
}

/// "Continuar" a partida guardada de [mode]; nada se não houver.
class ModeResumeCard extends ConsumerWidget {
  const new(this.mode, {super.key});

  static const continueKey = Key('mode-continue');

  final GameMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(modeSavedProvider(mode)).value;
    if (session == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: SudokuTokens.space3),
      child: ResumeCard(
        title: l.gameInProgress,
        summary: l.resumeSummary(
          sessionLabel(context, session),
          formatElapsed(session.elapsed),
        ),
        buttonKey: continueKey,
        onContinue: () => context.go(Routes.modeGame(mode)),
      ),
    );
  }
}

/// Começa uma partida de [mode] com um tabuleiro de [generator]. Pergunta
/// antes de trocar a que estiver guardada no mesmo modo.
Future<void> startModeGame(
  BuildContext context,
  WidgetRef ref, {
  required GameMode mode,
  required PuzzleGenerator generator,
  Difficulty level = Difficulty.medium,
}) async {
  final saved = await ref.read(modeSavedProvider(mode).future);
  if (!context.mounted) return;
  if (saved != null) {
    final ok = await confirmDiscard(
      context,
      level: sessionLabel(context, saved),
      time: formatElapsed(saved.elapsed),
    );
    if (!ok || !context.mounted) return;
  }
  final games = ref.read(modeRepositoryProvider).gameOf(mode);
  final result = await StartNewGame(generator, games)(level);
  if (!context.mounted) return;
  if (result case Err(:final error)) {
    developer.log('modo não gerou', name: 'sudoku.mode', error: error);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).generationFailed)),
    );
    return;
  }
  ref.invalidate(modeSavedProvider(mode));
  context.go(Routes.modeGame(mode));
}
