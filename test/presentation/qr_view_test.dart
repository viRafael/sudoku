import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/presentation/widgets/qr_view.dart';

void main() {
  test('nenhum código comum sai com falsos cantos', () {
    const letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567';
    final random = Random(1);
    for (final length in [29, 77, 98]) {
      for (var i = 0; i < 40; i++) {
        final text = [
          'SUDOKU:',
          for (var j = 0; j < length; j++) letters[random.nextInt(32)],
        ].join();
        expect(falseFinders(qrImageOf(text)), 0, reason: text);
      }
    }
  });
}
