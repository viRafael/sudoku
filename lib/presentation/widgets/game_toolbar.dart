import 'package:material_ui/material_ui.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';

/// Barra de ações: desfazer, refazer, lápis e, onde ela vale, dica.
class GameToolbar extends StatelessWidget {
  const new({
    required this.pencil,
    required this.canUndo,
    required this.canRedo,
    required this.onUndo,
    required this.onRedo,
    required this.onPencil,
    required this.onHint,
    super.key,
  });

  final bool pencil;
  final bool canUndo;
  final bool canRedo;
  final VoidCallback onUndo;
  final VoidCallback onRedo;
  final VoidCallback onPencil;

  /// `null` numa partida sem dica: o botão não aparece.
  final VoidCallback? onHint;

  static const undoKey = Key('tool-undo');
  static const redoKey = Key('tool-redo');
  static const pencilKey = Key('tool-pencil');
  static const hintKey = Key('tool-hint');

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final tools = [
      _Tool(
        key: undoKey,
        icon: Icons.undo,
        label: l.undo,
        onTap: canUndo ? onUndo : null,
      ),
      _Tool(
        key: redoKey,
        icon: Icons.redo,
        label: l.redo,
        onTap: canRedo ? onRedo : null,
      ),
      _Tool(
        key: pencilKey,
        icon: Icons.edit_outlined,
        label: l.pencil,
        selected: pencil,
        isToggle: true,
        onTap: onPencil,
      ),
      if (onHint != null)
        _Tool(
          key: hintKey,
          icon: Icons.lightbulb_outline,
          label: l.hint,
          onTap: onHint,
        ),
    ];
    // Rótulos curtos em largura fixa: a fonte do sistema amplia até 1,3×,
    // sem cortar as palavras (DS-09).
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Row(
        children: [
          for (var i = 0; i < tools.length; i++) ...[
            if (i > 0) const SizedBox(width: SudokuTokens.space2),
            Expanded(child: tools[i]),
          ],
        ],
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const new({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.isToggle = false,
    super.key,
  });

  final IconData icon;
  final bool isToggle;
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    final enabled = onTap != null;
    final fg = selected
        ? t.surface
        : (enabled ? t.ink : t.inkMuted.withValues(alpha: 0.5));
    return Semantics(
      button: true,
      // O lápis é lido como alternância, ligado ou desligado (QA-05).
      toggled: isToggle ? selected : null,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? t.ink : Colors.transparent,
        borderRadius: BorderRadius.circular(SudokuTokens.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: SudokuTokens.minTouch),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: fg),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
