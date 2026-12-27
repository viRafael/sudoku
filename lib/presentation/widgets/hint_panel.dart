import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/game_place.dart';
import 'package:sudoku/presentation/hint_text.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';

/// Painel da dica explicada, no lugar das ações e do teclado.
///
/// Três camadas: onde olhar, por que funciona (um ou mais passos) e o número.
/// O texto rola se não couber; os botões ficam sempre à vista.
class HintPanel extends ConsumerStatefulWidget {
  const new({super.key});

  static const textKey = Key('hint-text');

  /// "Por quê?", "Próximo passo" ou "Ver onde".
  static const nextKey = Key('hint-next');
  static const showKey = Key('hint-show-number');
  static const closeKey = Key('hint-close');

  @override
  ConsumerState<HintPanel> createState() => _HintPanelState();
}

class _HintPanelState extends ConsumerState<HintPanel> {
  final GlobalKey _text = GlobalKey();
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _focusText();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Leva o leitor de tela ao texto, que ele então lê. Sem isso, o foco ficaria
  /// num botão que sumiu.
  void _focusText() => WidgetsBinding.instance.addPostFrameCallback((_) {
    _text.currentContext?.findRenderObject()?.sendSemanticsEvent(
      const FocusSemanticEvent(),
    );
  });

  @override
  Widget build(BuildContext context) {
    ref.listen(gameControllerProvider.select((s) => s?.hint), (prev, next) {
      if (next == null || identical(prev, next)) return;
      if (_scroll.hasClients) _scroll.jumpTo(0);
      _focusText();
    });
    final state = ref.watch(gameControllerProvider);
    final open = state?.hint;
    if (state == null || open == null) return const SizedBox.shrink();
    final showErrors = ref.watch(
      gameSettingsProvider.select((s) => s.highlightErrors),
    );
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final controller = ref.read(gameControllerProvider.notifier);
    final content = _contentFor(l, open, state.session, showErrors: showErrors);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(SudokuTokens.radiusLg),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 12),
        child: Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Scrollbar(
                      controller: _scroll,
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(0, 10, 10, 4),
                        child: Semantics(
                          key: _text,
                          container: true,
                          label: content.spoken,
                          excludeSemantics: true,
                          child: SizedBox(
                            width: double.infinity,
                            child: Text.rich(
                              key: HintPanel.textKey,
                              TextSpan(
                                style: SudokuTokens.body.copyWith(
                                  fontSize: 15,
                                  height: 21 / 15,
                                  color: t.ink,
                                ),
                                children: [
                                  TextSpan(
                                    text: content.title,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      height: 24 / 17,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (content.steps case final steps?)
                                    TextSpan(
                                      text: '  $steps',
                                      style: SudokuTokens.caption.copyWith(
                                        color: t.inkMuted,
                                      ),
                                    ),
                                  TextSpan(text: '\n${content.body}'),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconAction(
                    key: HintPanel.closeKey,
                    icon: Icons.close,
                    size: 22,
                    tooltip: l.hintClose,
                    onPressed: controller.closeHint,
                  ),
                ],
              ),
            ),
            const SizedBox(height: SudokuTokens.space2),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _buttons(l, controller, content),
            ),
          ],
        ),
      ),
    );
  }

  /// O caminho sugerido fica em destaque; "Ver o número" está sempre ali.
  Widget _buttons(AppLocalizations l, GameController c, _Content content) {
    final next = content.next;
    Widget show({required bool primary}) => primary
        ? PrimaryButton(
            key: HintPanel.showKey,
            label: l.hintShowNumber,
            onPressed: c.showHintNumber,
          )
        : GhostButton(
            key: HintPanel.showKey,
            label: l.hintShowNumber,
            onPressed: c.showHintNumber,
          );
    // Largura fixa: a fonte do sistema amplia até 1,3×, como nas ações.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: next == null
          ? show(primary: true)
          : Row(
              children: [
                Expanded(
                  child: content.asks
                      ? GhostButton(label: l.hintNotNow, onPressed: c.closeHint)
                      : show(primary: false),
                ),
                const SizedBox(width: SudokuTokens.space2),
                Expanded(
                  child: PrimaryButton(
                    key: HintPanel.nextKey,
                    label: next,
                    onPressed: c.nextHintStep,
                  ),
                ),
              ],
            ),
    );
  }
}

/// O que o painel mostra numa camada.
class _Content {
  const new({
    required this.title,
    required this.body,
    this.steps,
    this.extra = '',
    this.next,
    this.asks = false,
  });

  final String title;
  final String body;

  /// "Passo 2 de 3", ou `null` se for um passo só.
  final String? steps;

  /// O que só se vê no tabuleiro, dito apenas ao leitor de tela.
  final String extra;

  /// Botão que avança, ou `null` se só falta o número.
  final String? next;

  /// É a pergunta "quer ver onde?": o número ainda não é oferecido.
  final bool asks;

  String get spoken =>
      [title, ?steps, body, if (extra.isNotEmpty) extra].join('. ');
}

_Content _contentFor(
  AppLocalizations l,
  OpenHint open,
  GameSession session, {
  required bool showErrors,
}) {
  final index = open.step;
  switch (open.hint) {
    case MistakeHint(:final cell):
      if (index == null && !showErrors) {
        return _Content(
          title: l.hintMistakeTitle,
          body: l.hintMistakeAsk,
          next: l.hintShowWhere,
          asks: true,
        );
      }
      return _Content(
        title: l.hintMistakeTitle,
        body: l.hintMistakeAt(
          session.board[cell].value,
          cellName(l, cell, session.variant),
        ),
      );
    case final LogicHint hint:
      final k = index ?? 0;
      final step = hint.steps[k];
      final total = hint.steps.length;
      return _Content(
        title: l.hintTechnique(step.technique.name),
        steps: total == 1 ? null : l.hintStepOf(k + 1, total),
        body: index == null
            ? hintLookText(l, step, session.variant)
            : hintWhyText(
                l,
                step,
                hint.candidatesAt(k, session.board),
                isFirst: k == 0,
                variant: session.variant,
              ),
        extra: index == null ? '' : hintBoardText(l, step, session.variant),
        next: index == null
            ? l.hintWhyButton
            : open.hasNext
            ? l.hintNext
            : null,
      );
  }
}
