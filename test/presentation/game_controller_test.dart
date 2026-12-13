import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

void main() {
  testWidgets('dois pedidos de partida ao mesmo tempo geram uma só', (
    tester,
  ) async {
    final h = Harness();
    await h.pump(tester);
    final c = h.container(tester).read(gameControllerProvider.notifier);
    final results = await Future.wait([
      c.startNew(Difficulty.easy),
      c.startNew(Difficulty.easy),
    ]);
    expect(results, [true, false]);
    expect(h.generator.requested, hasLength(1));
  });

  testWidgets('partida gerada com o app oculto nasce pausada', (tester) async {
    final h = Harness();
    await h.pump(tester);
    final c = h.container(tester).read(gameControllerProvider.notifier);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    expect(await c.startNew(Difficulty.easy), isTrue);
    final st = h.container(tester).read(gameControllerProvider)!;
    expect(st.session.isPaused, isTrue);
    expect(c.isRunning, isFalse, reason: 'o tempo oculto não conta');
    await tester.pump();
    expect(h.gameRepo.stored?.isPaused, isTrue);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });

  testWidgets('retomar uma partida que já corre não reinicia o relógio', (
    tester,
  ) async {
    final h = Harness(saved: newSession());
    await h.pump(tester);
    final c = h.container(tester).read(gameControllerProvider.notifier)
      ..resume();
    await tester.pump(const Duration(seconds: 2));
    final before = c.elapsed;
    c.resume();
    expect(c.elapsed, greaterThanOrEqualTo(before));
  });

  testWidgets('salvamento que falhou é repetido quando o app volta', (
    tester,
  ) async {
    final h = Harness(saved: newSession());
    await h.pump(tester);
    final c = h.container(tester).read(gameControllerProvider.notifier)
      ..resume();
    h.gameRepo.failSave = true;
    c.pause();
    await tester.pump();
    final saves = h.gameRepo.saves;
    h.gameRepo.failSave = false;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(h.gameRepo.saves, greaterThan(saves));
    expect(h.gameRepo.stored?.isPaused, isTrue);
  });
}
