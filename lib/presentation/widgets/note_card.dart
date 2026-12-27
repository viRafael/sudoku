import 'package:material_ui/material_ui.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';

/// Bloco com fundo próprio, como os das configurações e das estatísticas.
class SurfaceCard extends StatelessWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: SudokuTokens.of(context).surface,
      borderRadius: BorderRadius.circular(SudokuTokens.radiusLg),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: child,
    ),
  );
}

/// Aviso num bloco.
class NoteCard extends StatelessWidget {
  const new(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    child: Text(
      text,
      style: SudokuTokens.body.copyWith(color: SudokuTokens.of(context).ink),
    ),
  );
}
