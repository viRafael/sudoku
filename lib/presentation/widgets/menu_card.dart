import 'package:material_ui/material_ui.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';

/// Uma escolha de [MenuCard].
@immutable
class MenuItem {
  const new({
    required this.title,
    required this.onTap,
    this.subtitle,
    this.busy = false,
    this.key,
  });

  final Key? key;
  final String title;
  final String? subtitle;

  /// Mostra um indicador no lugar da seta.
  final bool busy;
  final VoidCallback? onTap;
}

/// Escolhas num bloco, uma por linha. As linhas crescem com a fonte.
class MenuCard extends StatelessWidget {
  const new({required this.items, super.key});

  final List<MenuItem> items;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(SudokuTokens.radiusLg),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, item) in items.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: t.lineSoft),
            InkWell(
              key: item.key,
              onTap: item.onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: SudokuTokens.button.copyWith(color: t.ink),
                            ),
                            if (item.subtitle case final subtitle?)
                              Text(
                                subtitle,
                                style: SudokuTokens.caption.copyWith(
                                  color: t.inkMuted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: SudokuTokens.space3),
                      if (item.busy)
                        SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: t.inkMuted,
                          ),
                        )
                      else
                        Icon(Icons.chevron_right, size: 20, color: t.inkMuted),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
