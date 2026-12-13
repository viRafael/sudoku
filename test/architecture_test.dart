import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Importações proibidas por camada (tabela de camadas da PRD, AR-06).
const _forbidden = {
  'lib/domain': [
    'package:sudoku/data/',
    'package:sudoku/presentation/',
    'package:sudoku/app/',
    'package:flutter',
    'package:material_ui',
    'dart:io',
  ],
  'lib/presentation': [
    'package:sudoku/data/',
    'package:sudoku/app/',
    'dart:io',
  ],
  'lib/data': ['package:sudoku/presentation/', 'package:sudoku/app/'],
};

void main() {
  for (final MapEntry(key: dir, value: banned) in _forbidden.entries) {
    test('$dir respeita as camadas', () {
      final offenders = <String>[];
      for (final file in Directory(dir).listSync(recursive: true)) {
        if (file is! File || !file.path.endsWith('.dart')) continue;
        for (final line in file.readAsLinesSync()) {
          if (!line.startsWith('import ')) continue;
          for (final b in banned) {
            if (line.contains("'$b")) offenders.add('${file.path}: $line');
          }
        }
      }
      expect(offenders, isEmpty);
    });
  }
}
