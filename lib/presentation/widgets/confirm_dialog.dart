import 'package:material_ui/material_ui.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';

/// Confirma o descarte da partida em andamento (RF16). `true` = descartar.
Future<bool> confirmDiscard(
  BuildContext context, {
  required String level,
  required String time,
}) {
  final l = AppLocalizations.of(context);
  return confirmAction(
    context,
    title: l.discardTitle,
    body: l.discardBody(level, time),
    confirm: l.discard,
  );
}

/// Pergunta antes de uma ação sem volta. `true` = a pessoa confirmou.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x731A1714),
    builder: (context) {
      final l = AppLocalizations.of(context);
      final t = SudokuTokens.of(context);
      return AlertDialog(
        backgroundColor: t.surface,
        contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
        actionsPadding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        title: Text(title, style: SudokuTokens.title.copyWith(color: t.ink)),
        content: Text(
          body,
          style: SudokuTokens.body.copyWith(fontSize: 15, color: t.inkMuted),
        ),
        actions: [
          GhostButton(
            label: l.cancel,
            expand: false,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          PrimaryButton(
            label: confirm,
            expand: false,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
