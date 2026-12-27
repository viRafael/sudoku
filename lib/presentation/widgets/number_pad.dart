import 'package:material_ui/material_ui.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';

/// Teclado numérico em duas fileiras: números de 1 a [count] e a borracha. Sem
/// estado: recebe quantos faltam de cada número e se o lápis está ligado, e
/// emite eventos.
class NumberPad extends StatelessWidget {
  const new({
    required this.onNumber,
    required this.onErase,
    required this.remaining,
    this.count = 9,
    this.hideCompleted = true,
    this.pencil = false,
    this.numberFirst = false,
    this.pinned,
    super.key,
  });

  /// Maior número: 9 ou 6.
  final int count;
  final ValueChanged<int> onNumber;
  final VoidCallback onErase;

  /// Quantas vezes cada número ainda falta, mostrado no canto da tecla.
  final int Function(int n) remaining;

  /// Esconde a tecla do número que não falta mais. O espaço fica vazio para
  /// o teclado não mudar de lugar.
  final bool hideCompleted;

  /// Lápis ligado: as teclas mostram o número pequeno, como uma anotação,
  /// e um lápis no canto (NU-05).
  final bool pencil;

  /// Modo "número primeiro": as teclas são alternâncias.
  final bool numberFirst;

  /// Número preso, com a tecla em cores invertidas.
  final int? pinned;

  static Key keyFor(int n) => Key('key-$n');

  /// Contador no canto da tecla.
  static Key remainingKey(int n) => Key('key-$n-remaining');

  static const eraseKey = Key('key-erase');

  /// Altura das teclas.
  static const double keyHeight = 56;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    final l = AppLocalizations.of(context);
    // Cinco teclas por fileira, ou quatro no 6×6, com a borracha em dobro.
    final first = (count + 1) ~/ 2 + (count == 9 ? 0 : 1);
    Widget slot(Widget child, {int flex = 1}) => Expanded(
      flex: flex,
      child: SizedBox(height: keyHeight, child: child),
    );
    Widget key(int n) {
      final left = remaining(n);
      if (hideCompleted && left == 0) return slot(const SizedBox.shrink());
      final active = n == pinned;
      final muted = active ? t.surface : t.inkMuted;
      return slot(
        _Key(
          key: keyFor(n),
          label: l.keyRemaining(pencil ? l.noteKey(n) : l.numberKey(n), left),
          background: active ? t.ink : t.surface,
          toggled: numberFirst ? active : null,
          onTap: () => onNumber(n),
          child: Stack(
            children: [
              Center(
                child: Text(
                  '$n',
                  style: TextStyle(
                    fontSize: pencil ? 18 : 24,
                    fontWeight: FontWeight.w500,
                    color: active ? t.surface : (pencil ? t.inkMuted : t.ink),
                  ),
                ),
              ),
              if (pencil)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Icon(Icons.edit_outlined, size: 12, color: muted),
                ),
              Positioned(
                right: 7,
                bottom: 4,
                child: Text(
                  '$left',
                  key: remainingKey(n),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    Widget row(List<Widget> children) => Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: SudokuTokens.space2),
          children[i],
        ],
      ],
    );
    // As teclas têm tamanho fixo: a fonte do sistema amplia até 1,3×.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          row([for (var n = 1; n <= first; n++) key(n)]),
          const SizedBox(height: SudokuTokens.space2),
          row([
            for (var n = first + 1; n <= count; n++) key(n),
            slot(
              // Borracha com nome, como as outras ferramentas (NU-06).
              _Key(
                key: eraseKey,
                label: l.erase,
                background: t.surface,
                onTap: onErase,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.backspace_outlined, size: 20, color: t.ink),
                      const SizedBox(height: 2),
                      Text(
                        l.erase,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: t.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              flex: count == 9 ? 1 : 2,
            ),
          ]),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const new({
    required this.label,
    required this.background,
    required this.onTap,
    required this.child,
    this.toggled,
    super.key,
  });

  final String label;
  final Color background;

  /// Estado de alternância para o leitor de tela, ou `null` se for uma tecla
  /// comum.
  final bool? toggled;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: toggled,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(SudokuTokens.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: child),
      ),
    );
  }
}
