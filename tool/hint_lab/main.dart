// Sudoku Teste: o app completo, mais uma lista de partidas prontas para ver a
// dica de cada técnica e o teste no celular (diário e leitor de QR). Nada
// daqui entra no Sudoku oficial, que parte de lib/main.dart.
//
//   ORG_GRADLE_PROJECT_teste=true \
//     flutter build apk --release -t tool/hint_lab/main.dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app/app.dart';
import 'package:sudoku/main.dart' as sudoku;

import 'hint_lab.dart';

Future<void> main() async => runApp(
  ProviderScope(
    overrides: [...await sudoku.loadOverrides(), ...hintLabOverrides],
    child: const SudokuApp(),
  ),
);
