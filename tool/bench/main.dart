// App que mede a geração de tabuleiros no celular. Não faz parte do Sudoku.
//
//   ORG_GRADLE_PROJECT_medicao=true \
//     flutter build apk --release -t tool/bench/main.dart
import 'package:material_ui/material_ui.dart';

import 'bench_page.dart';

void main() => runApp(
  MaterialApp(
    title: 'Sudoku Medição',
    theme: ThemeData(colorSchemeSeed: const Color(0xFFFF4D00)),
    home: const BenchPage(),
  ),
);
