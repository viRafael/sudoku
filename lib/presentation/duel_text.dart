import 'dart:developer' as developer;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/entities/duel_code.dart';
import 'package:sudoku/domain/services/duel_codec.dart';
import 'package:sudoku/domain/usecases/duel_actions.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/duel_controller.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/routes.dart';

/// Mensagem para a outra pessoa: o que é, o que fazer com ela e o código.
///
/// A do resultado não diz o tempo: quem ainda não jogou não deve saber.
String duelMessage(BuildContext context, Duel duel, DuelCode code) {
  final l = AppLocalizations.of(context);
  final level = difficultyLabel(context, duel.level);
  final text = DuelCodec.encode(code);
  return switch (code) {
    DuelRematch() => l.duelRematchMessage(level, text),
    DuelInvite() => l.duelInviteMessage(level, text),
    DuelReport() => l.duelResultMessage(level, text),
  };
}

void showDuelNotice(BuildContext context, String text) =>
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(text), duration: const Duration(seconds: 6)),
      );

Future<void> copyDuelMessage(BuildContext context, String message) async {
  await Clipboard.setData(ClipboardData(text: message));
  if (!context.mounted) return;
  showDuelNotice(context, AppLocalizations.of(context).duelCopied);
}

/// Abre a escolha de app do sistema. Se ela falhar, a mensagem é copiada.
Future<void> shareDuelMessage(
  BuildContext context,
  WidgetRef ref,
  String message,
) async {
  try {
    await ref.read(textSharerProvider).share(message);
  } on Object catch (e) {
    developer.log('envio falhou', name: 'sudoku.duel', error: e);
    if (context.mounted) await copyDuelMessage(context, message);
  }
}

/// Lê o texto copiado e abre o duelo dele, ou diz por que não serve.
Future<void> pasteDuelCode(BuildContext context, WidgetRef ref) async {
  final data = await Clipboard.getData(Clipboard.kTextPlain);
  if (!context.mounted) return;
  await _receive(context, ref, data?.text ?? '');
}

/// Lê um QR com a câmera e abre o duelo dele. Sem câmera ou sem permissão,
/// sugere o código de texto.
Future<void> scanDuelCode(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final String? text;
  try {
    text = await ref.read(qrScannerProvider).scan(l.duelScanPrompt);
  } on Object catch (e) {
    developer.log('câmera falhou', name: 'sudoku.duel', error: e);
    if (context.mounted) showDuelNotice(context, l.duelNoCamera);
    return;
  }
  if (text != null && context.mounted) await _receive(context, ref, text);
}

Future<void> _receive(BuildContext context, WidgetRef ref, String text) async {
  final duels = ref.read(duelControllerProvider.notifier);
  final received = await duels.receive(text);
  if (!context.mounted) return;
  switch (received) {
    case CodeAccepted(:final id, :final rematch):
      final book = ref.read(duelControllerProvider).value?.valueOrNull;
      ScaffoldMessenger.of(context).clearSnackBars();
      if (rematch != null) {
        final l = AppLocalizations.of(context);
        showDuelNotice(context, switch (rematch) {
          KeptRematch.mine => l.duelRematchMine,
          KeptRematch.theirs => l.duelRematchTheirs,
        });
      }
      context.go(
        // Com a revanche dupla, a página mostra o código a enviar.
        book?[id]?.state == DuelState.playing && rematch == null
            ? Routes.duelGame(id)
            : Routes.duelPage(id),
      );
    case CodeRefused(:final reason):
      showDuelNotice(context, _refusal(AppLocalizations.of(context), reason));
  }
}

String _refusal(AppLocalizations l, CodeRefusal reason) => switch (reason) {
  CodeRefusal.notFound => l.duelCodeNotFound,
  CodeRefusal.newer => l.duelCodeNewer,
  CodeRefusal.badPuzzle => l.duelCodeBadPuzzle,
  CodeRefusal.own => l.duelCodeOwn,
  CodeRefusal.unknownDuel => l.duelCodeUnknown,
  CodeRefusal.alreadyPlayed => l.duelCodeAlreadyPlayed,
  CodeRefusal.bothRematchesStarted => l.duelCodeBothRematches,
  CodeRefusal.alreadyHasResult => l.duelCodeHasResult,
  CodeRefusal.failed => l.duelFailed,
};
