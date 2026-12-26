import 'package:material_ui/material_ui.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';

/// Botão de ação principal: fundo accent, texto on-accent.
class PrimaryButton extends StatelessWidget {
  const new({
    required this.label,
    required this.onPressed,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    return SizedBox(
      width: expand ? double.infinity : null,
      height: SudokuTokens.minTouch,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: t.accent,
          foregroundColor: t.onAccent,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          textStyle: _buttonText(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SudokuTokens.radiusMd),
          ),
        ),
        // Numa largura curta com fonte grande, encolhe em vez de quebrar.
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
      ),
    );
  }
}

/// Botão secundário sem fundo.
class GhostButton extends StatelessWidget {
  const new({
    required this.label,
    required this.onPressed,
    this.expand = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    return SizedBox(
      width: expand ? double.infinity : null,
      height: SudokuTokens.minTouch,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: t.ink,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          textStyle: _buttonText(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SudokuTokens.radiusMd),
          ),
        ),
        // Numa largura curta com fonte grande, encolhe em vez de quebrar.
        child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
      ),
    );
  }
}

/// Botão de ícone com área de toque de 48px.
class IconAction extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 24,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      iconSize: size,
      color: SudokuTokens.of(context).ink,
      constraints: const BoxConstraints.tightFor(
        width: SudokuTokens.minTouch,
        height: SudokuTokens.minTouch,
      ),
      icon: Icon(icon),
    );
  }
}

/// Barra superior com 48px de altura: ação à esquerda, título e ação à
/// direita.
class TopBar extends StatelessWidget {
  const new({this.leading, this.title, this.trailing, super.key});

  final Widget? leading;
  final Widget? title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: SudokuTokens.minTouch,
      child: Row(
        children: [
          leading ?? const SizedBox(width: SudokuTokens.minTouch),
          Expanded(
            child: DefaultTextStyle.merge(
              style: TextStyle(
                fontSize: 18,
                height: 24 / 18,
                fontWeight: FontWeight.w600,
                color: SudokuTokens.of(context).ink,
              ),
              textAlign: TextAlign.center,
              child: title ?? const SizedBox.shrink(),
            ),
          ),
          trailing ?? const SizedBox(width: SudokuTokens.minTouch),
        ],
      ),
    );
  }
}

TextStyle _buttonText(BuildContext context) =>
    (Theme.of(context).textTheme.labelLarge ?? const TextStyle()).merge(
      SudokuTokens.button.copyWith(fontSize: 15),
    );
