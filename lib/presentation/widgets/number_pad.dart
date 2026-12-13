import 'package:material_ui/material_ui.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';

/// Teclado numérico 5×2: números de 1 a 9 e a borracha. Sem estado: recebe
/// quais teclas esconder e emite eventos.
class NumberPad extends StatelessWidget {
  const new({
    required this.onNumber,
    required this.onErase,
    this.hidden = const {},
    super.key,
  });

  final ValueChanged<int> onNumber;
  final VoidCallback onErase;

  /// Números cujas teclas somem (os nove já estão corretos). O espaço fica
  /// vazio para o teclado não mudar de lugar.
  final Set<int> hidden;

  static Key keyFor(int n) => Key('key-$n');

  static const eraseKey = Key('key-erase');

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    final l = AppLocalizations.of(context);
    Widget slot(Widget child) =>
        Expanded(child: SizedBox(height: 52, child: child));
    Widget key(int n) => slot(
      hidden.contains(n)
          ? const SizedBox.shrink()
          : _Key(
              key: keyFor(n),
              label: l.numberKey(n),
              background: t.surface,
              onTap: () => onNumber(n),
              child: Text(
                '$n',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w500,
                  color: t.ink,
                ),
              ),
            ),
    );
    Widget row(List<Widget> children) => Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: SudokuTokens.space2),
          children[i],
        ],
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row([for (var n = 1; n <= 5; n++) key(n)]),
        const SizedBox(height: SudokuTokens.space2),
        row([
          for (var n = 6; n <= 9; n++) key(n),
          slot(
            _Key(
              key: eraseKey,
              label: l.erase,
              background: Colors.transparent,
              onTap: onErase,
              child: Icon(Icons.backspace_outlined, size: 22, color: t.ink),
            ),
          ),
        ]),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const new({
    required this.label,
    required this.background,
    required this.onTap,
    required this.child,
    super.key,
  });

  final String label;
  final Color background;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(SudokuTokens.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Center(child: child),
        ),
      ),
    );
  }
}
