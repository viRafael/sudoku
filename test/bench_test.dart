import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../tool/bench/bench.dart';
import '../tool/bench/bench_page.dart';

void main() {
  test('mede tempo, falhas e dica de cada nível', () {
    for (final name in benchProfiles.keys) {
      final r = measure(name, 3);
      expect(r.times, hasLength(3));
      expect(r.failures, 0);
      expect(r.hintMax, greaterThan(0));
      expect(r.report, contains('falhas 0 em 3'));
    }
  });

  test('p95 acima de 1 s ou qualquer falha fica fora da meta', () {
    BenchResult result(double ms, int failures) => BenchResult(
      name: 'x',
      first: 1,
      times: List.filled(20, ms),
      failures: failures,
      hintMax: 1,
    );
    expect(result(999, 0).ok, isTrue);
    expect(result(1000, 0).ok, isFalse);
    expect(result(10, 1).report, contains('FORA DA META'));
  });

  testWidgets('a tela mede todos os níveis e oferece copiar', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: BenchPage(count: 2, useIsolate: false)),
    );
    await tester.tap(find.text('Medir'));
    await tester.pumpAndSettle();
    for (final name in benchProfiles.keys) {
      expect(find.textContaining('$name: '), findsOneWidget);
    }
    expect(find.text('Copiar resultado'), findsOneWidget);
  });
}
