import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/hint_lab/device_check.dart';
import '../tool/hint_lab/hint_lab.dart';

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

  // Os apps à parte (tool/hint_lab, tool/bench) não podem entrar no oficial. O
  // CI confere o mesmo no pacote pronto, com tool/release/check_official.py.
  test('lib não usa nada dos apps de teste', () {
    final offenders = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File && file.path.endsWith('.dart'))
          for (final line in file.readAsLinesSync())
            if (line.contains(RegExp('hint_lab|/tool/|Partidas de teste')))
              '${file.path}: $line',
    ];
    expect(offenders, isEmpty);
  });

  test('o verificador do pacote procura os textos dos apps de teste', () {
    final checker = File('tool/release/check_official.py').readAsStringSync();
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    final names = RegExp(r'\["appLabel"\] = "(.+)"')
        .allMatches(gradle)
        .map((m) => m[1]!)
        .where((name) => name != 'Sudoku');
    final suffixes = RegExp('applicationIdSuffix = "(.+)"')
        .allMatches(gradle)
        .map((m) => '{ID}${m[1]}');
    expect(names, hasLength(3));
    expect(suffixes, hasLength(3));
    for (final text in [
      ...names,
      ...suffixes,
      HintLabHome.title,
      DeviceCheckPage.title,
    ]) {
      expect(checker, contains('"$text"'), reason: text);
    }
  });
}
