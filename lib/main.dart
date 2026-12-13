import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const SudokuApp());
}

/// Ponto de partida provisório; as telas chegam na etapa 5.
class SudokuApp extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Sudoku',
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: Center(child: Text('Sudoku'))),
    );
  }
}
