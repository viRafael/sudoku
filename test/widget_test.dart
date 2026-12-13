import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/main.dart';

void main() {
  testWidgets('o app abre', (tester) async {
    await tester.pumpWidget(const SudokuApp());
    expect(find.text('Sudoku'), findsOneWidget);
  });
}
