import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/app/app.dart';
import 'package:sudoku/app/providers.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/settings_controller.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';

import 'support/fakes.dart';

void main() {
  // Monta o app como o main: partida salva e configurações lidas antes
  // chegam aos controladores, e o repositório é a mesma instância.
  testWidgets('appOverrides entrega a partida salva e as configurações', (
    tester,
  ) async {
    final games = FakeGameRepository();
    final stats = FakeStatsRepository();
    final daily = FakeDailyRepository();
    final duels = FakeDuelRepository();
    const settings = Settings(theme: AppTheme.dark, sound: true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: appOverrides(
          games: games,
          settingsRepository: FakeSettingsRepository(),
          stats: stats,
          daily: daily,
          duels: duels,
          modes: FakeModeRepository(),
          settings: settings,
          saved: newSession(),
        ),
        child: const SudokuApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(HomeScreen.continueKey), findsOneWidget);
    final c = ProviderScope.containerOf(tester.element(find.byType(SudokuApp)));
    expect(c.read(gameControllerProvider), isNotNull);
    expect(c.read(settingsControllerProvider), settings);
    expect(identical(c.read(gameRepositoryProvider), games), isTrue);
    expect(identical(c.read(statsRepositoryProvider), stats), isTrue);
    expect(identical(c.read(dailyRepositoryProvider), daily), isTrue);
    expect(daily.loads, 0, reason: 'abrir o app não lê o diário');
    expect(identical(c.read(duelRepositoryProvider), duels), isTrue);
    expect(stats.loads, 0, reason: 'abrir o app não lê as estatísticas');
  });
}
