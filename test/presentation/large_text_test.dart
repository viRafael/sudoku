import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/presentation/screens/completion_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/widgets/number_pad.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

/// RNF08: com a fonte do sistema ampliada (2×, o máximo do Android 14) num
/// celular pequeno, nenhuma tela estoura o layout. Overflow falha o teste.
void main() {
  setUp(() {
    final binding = TestWidgetsFlutterBinding.ensureInitialized();
    binding.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(binding.platformDispatcher.clearTextScaleFactorTestValue);
  });

  for (final language in [AppLanguage.english, AppLanguage.portugueseBrazil]) {
    final settings = Settings(language: language);

    testWidgets('${language.name}: início, jogo, pausa e conclusão', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 720);
      addTearDown(tester.view.resetPhysicalSize);
      await Harness(saved: almostSolved(), settings: settings).pump(tester);
      tester.view.physicalSize = const Size(360, 720);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(HomeScreen.continueKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.pause));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(GameScreen.resumeKey));
      await tester.pumpAndSettle();
      await tapCell(tester, 2);
      await tester.tap(find.byKey(NumberPad.keyFor(4)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // A miniatura empurra os botões, mas eles continuam alcançáveis.
      await tester.ensureVisible(find.byKey(CompletionScreen.newGameKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(CompletionScreen.newGameKey));
      await tester.pumpAndSettle();
      expect(find.byType(GameScreen), findsOneWidget);
    });

    testWidgets('${language.name}: configurações', (tester) async {
      await Harness(settings: settings).pump(tester);
      tester.view.physicalSize = const Size(360, 720);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
