import 'package:material_ui/material_ui.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';

/// Uma partida em andamento, com "Continuar".
class ResumeCard extends StatelessWidget {
  const new({
    required this.title,
    required this.summary,
    required this.buttonKey,
    required this.onContinue,
    super.key,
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
          expandedUnless(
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

/// Ocupa o que sobra da linha, ou nada muda se os itens estão empilhados.
Widget expandedUnless({required bool stacked, required Widget child}) =>
    stacked ? child : Expanded(child: child);
