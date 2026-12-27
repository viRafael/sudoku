import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/data/services/system_channel.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/services/daily_puzzle_source.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';

import '../tool/hint_lab/daily_check.dart';
import '../tool/hint_lab/device_check.dart';
import '../tool/hint_lab/qr_samples.dart';
import 'support/daily_reference.dart';
import 'support/fakes.dart';

/// Devolve os tabuleiros fixos; [wrong] troca o de um deles.
class _References implements DailyPuzzleSource {
  int? wrong;

  @override
  Future<GeneratedPuzzle> generate(DailyPuzzle p) async {
    final i = dailyBoards.indexWhere(
      (b) => b.$1 == '${p.date}' && b.$2 == p.level,
    );
    final givens = i < 0 || i == wrong ? '0' * 81 : dailyBoards[i].$4;
    return GeneratedPuzzle(
      givens: [for (final c in givens.split('')) int.parse(c)],
      solution: puzzleSolution,
    );
  }
}

void main() {
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  test('a meta é o p95 abaixo de 0,5 s, sem falhas', () {
    DailyTiming of(double ms, int failures) =>
        DailyTiming(Difficulty.hard, List.filled(200, ms), failures);
    expect(of(499, 0).ok, isTrue);
    expect(of(500, 0).ok, isFalse);
    expect(of(10, 1).ok, isFalse);
    // 200 tempos de 1 a 200: mediana, p95 e máximo.
    final timing = DailyTiming(Difficulty.easy, [
      for (var i = 200; i > 0; i--) i.toDouble(),
    ], 0);
    expect(
      timing.report,
      'Fácil: OK | mediana 101 ms | p95 190 ms | máx. 200 ms | '
      'falhas 0 em 200',
    );
  });

  testWidgets('mede, confere, lê os dois QR e copia tudo', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    final source = _References();
    String? scanned;
    String? copied;
    messenger
      ..setMockMethodCallHandler(SystemChannel.channel, (call) async {
        expect(call.method, 'scanQr');
        return scanned;
      })
      ..setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
    addTearDown(() {
      messenger
        ..setMockMethodCallHandler(SystemChannel.channel, null)
        ..setMockMethodCallHandler(SystemChannels.platform, null);
    });
    await tester.pumpWidget(
      MaterialApp(home: DeviceCheckPage(source: source, count: 3)),
    );
    Future<String> tap(Key key) async {
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(DeviceCheckPage.copyKey));
      await tester.pumpAndSettle();
      return copied!;
    }

    expect(await tap(DeviceCheckPage.copyKey), contains('não medida'));
    final measured = await tap(DeviceCheckPage.measureKey);
    for (final name in ['Fácil', 'Médio', 'Difícil', 'Especialista']) {
      expect(measured, contains('  $name: '));
    }
    expect(measured, contains('falhas 0 em 3'));
    expect(await tap(DeviceCheckPage.boardsKey), contains('OK, 16 de 16'));
    source.wrong = 2;
    expect(
      await tap(DeviceCheckPage.boardsKey),
      contains('DIFERENTES: 2026-12-01 Difícil'),
    );

    expect(await tap(DeviceCheckPage.scanKey), contains('fechado sem ler'));
    scanned = 'https://exemplo';
    expect(await tap(DeviceCheckPage.scanKey), contains('OUTRO TEXTO: http'));
    scanned = qrSamples['Convite'];
    expect(
      await tap(DeviceCheckPage.scanKey),
      allOf(contains('Convite: lido certo'), contains('Revanche: não lido')),
    );
    scanned = qrSamples['Revanche'];
    expect(
      await tap(DeviceCheckPage.scanKey),
      allOf(contains('Convite: lido certo'), contains('Revanche: lido certo')),
    );
  });
}
