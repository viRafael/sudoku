import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/widgets/board_semantics.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

void main() {
  test('saltos mantêm a posição e dão a volta', () {
    expect(BoardSemantics.jumpBox(0, 1), 3);
    expect(BoardSemantics.jumpBox(8, 1), 29, reason: 'bloco 3 para o 4');
    expect(BoardSemantics.jumpBox(0, -1), 60, reason: 'bloco 1 para o 9');
    expect(BoardSemantics.jumpRow(2, 1), 11);
    expect(BoardSemantics.jumpRow(2, -1), 74);
    for (var i = 0; i < Variant.classic.cellCount; i++) {
      expect(BoardSemantics.jumpBox(BoardSemantics.jumpBox(i, 1), -1), i);
      expect(BoardSemantics.jumpRow(BoardSemantics.jumpRow(i, 1), -1), i);
    }
  });

  test('qualquer célula a no máximo 8 gestos de qualquer outra', () {
    var frontier = {0};
    final seen = {0};
    var steps = 0;
    while (seen.length < Variant.classic.cellCount) {
      steps++;
      frontier = {
        for (final i in frontier) ...[
          BoardSemantics.jumpBox(i, 1),
          BoardSemantics.jumpBox(i, -1),
          BoardSemantics.jumpRow(i, 1),
          BoardSemantics.jumpRow(i, -1),
          if (i < 80) i + 1,
          if (i > 0) i - 1,
        ],
      }.difference(seen);
      seen.addAll(frontier);
    }
    expect(steps, lessThanOrEqualTo(8));
  });

  testWidgets('a ação leva o foco do leitor de tela à célula certa', (
    tester,
  ) async {
    final focused = <int>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        if (message case {'type': 'focus', 'nodeId': final int id}) {
          focused.add(id);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            SystemChannels.accessibility,
            null,
          ),
    );
    await Harness(saved: newSession()).pump(tester);
    await tester.tap(find.byKey(HomeScreen.continueKey));
    await tester.pumpAndSettle();

    final first = cellLabel('Row 1, column 1: 5, fixed');
    void act(String label) => tester.semantics.customAction(
      first,
      CustomSemanticsAction(label: label),
    );
    int nodeAt(String label) => cellLabel(label).evaluate().single.id;

    act('Next box');
    act('Next row');
    await tester.pump();
    expect(focused, [
      nodeAt('Row 1, column 4: empty'),
      nodeAt('Row 2, column 1: 6, fixed'),
    ]);
  });
}
