import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/hint_text.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/screens/modes_screen.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/board_painter.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';
import 'package:sudoku/presentation/widgets/menu_card.dart';
import 'package:sudoku/presentation/widgets/note_card.dart';

/// Escolha da técnica a treinar. Todas liberadas, sem marca de feitas.
class TrainingScreen extends StatelessWidget {
  const new({super.key});

  static Key techniqueKey(HintTechnique t) => Key('training-${t.name}');

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ModePageFrame(
      title: l.modeName(GameMode.training.name),
      onBack: () => context.go(Routes.modes),
      children: [
        const ModeResumeCard(GameMode.training),
        ModeCaption(l.trainingHelp),
        const SizedBox(height: SudokuTokens.space3),
        MenuCard(
          items: [
            for (final t in HintTechnique.trainable)
              MenuItem(
                key: techniqueKey(t),
                title: l.hintTechnique(t.name),
                onTap: () => context.go(Routes.learn(t)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Explica [technique] com um exemplo, antes do treino.
class TechniqueScreen extends ConsumerStatefulWidget {
  const new({required this.technique, super.key});

  static const startKey = Key('training-start');
  static const exampleKey = Key('training-example');

  final HintTechnique technique;

  @override
  ConsumerState<TechniqueScreen> createState() => _TechniqueScreenState();
}

class _TechniqueScreenState extends ConsumerState<TechniqueScreen> {
  bool _starting = false;

  Future<void> _start() async {
    if (_starting) return;
    setState(() => _starting = true);
    await startModeGame(
      context,
      ref,
      mode: GameMode.training,
      generator: ref.read(modePuzzlesProvider).training(widget.technique),
    );
    if (mounted) setState(() => _starting = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final technique = widget.technique;
    final givens = ref.watch(modePuzzlesProvider).example(technique);
    final hint = ref.watch(techniqueFinderProvider).explain(givens);
    return ModePageFrame(
      title: l.hintTechnique(technique.name),
      onBack: () => context.go(Routes.modePage(GameMode.training)),
      children: [
        NoteCard(l.trainingAbout(technique.name)),
        if (hint != null) ...[
          const SizedBox(height: SudokuTokens.space4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Semantics(
              header: true,
              child: Text(
                l.trainingExample,
                style: SudokuTokens.title.copyWith(color: t.ink),
              ),
            ),
          ),
          const SizedBox(height: SudokuTokens.space2),
          _Example(givens: givens, hint: hint),
        ],
        const SizedBox(height: SudokuTokens.space4),
        PrimaryButton(
          key: TechniqueScreen.startKey,
          label: l.trainingStart,
          onPressed: _starting ? null : _start,
        ),
        const SizedBox(height: SudokuTokens.space3),
        ModeCaption(l.trainingNote),
      ],
    );
  }
}

/// O tabuleiro com as marcas da dica e o porquê do primeiro passo.
class _Example extends StatelessWidget {
  const new({required this.givens, required this.hint});

  final List<int> givens;
  final LogicHint hint;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final board = Board.fromGivens(givens);
    final step = hint.steps.first;
    final why = hintWhyText(
      l,
      step,
      hint.candidatesAt(0, board),
      isFirst: true,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: AspectRatio(
              aspectRatio: 1,
              child: Semantics(
                image: true,
                label: '${l.trainingExampleBoard}. ${hintBoardText(l, step)}',
                child: CustomPaint(
                  key: TechniqueScreen.exampleKey,
                  painter: BoardPainter(
                    session: GameSession(
                      difficulty: Difficulty.medium,
                      board: board,
                      // Só para desenhar: as casas vazias seguem vazias.
                      solution: givens,
                    ),
                    tokens: SudokuTokens.of(context),
                    fontFamily: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.fontFamily,
                    selected: null,
                    highlightNumber:
                        sameNumberTechniques.contains(step.technique)
                        ? step.placement?.value
                        : null,
                    highlightUnits: false,
                    showErrors: false,
                    hint: HintMarks.step(hint, 0, board),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: SudokuTokens.space3),
        NoteCard(why),
      ],
    );
  }
}
