import 'package:material_ui/material_ui.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';

/// Sair do duelo não para o tempo: avisa na tela seguinte.
void warnClockRunning(BuildContext context) => ScaffoldMessenger.of(context)
    .showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).duelStillRunning)),
    );
