import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/presentation/screens/settings_screen.dart';

import '../support/app_harness.dart';

Future<Harness> openSettings(WidgetTester tester) async {
  final h = Harness();
  await h.pump(tester);
  // Tela alta, para a lista inteira aparecer sem rolar.
  tester.view.physicalSize = const Size(390, 1600);
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Settings'));
  await tester.pumpAndSettle();
  return h;
}

void main() {
  testWidgets('mostra todas as opções com os valores padrão', (tester) async {
    await openSettings(tester);
    for (final text in [
      'Language',
      'Theme',
      'Highlight mistakes',
      'Highlight matching numbers',
      'Highlight row, column and box',
      'Show timer',
      'Hide completed numbers on the keypad',
      'Highlight repeated numbers',
      'Pick the number first, then the cells',
      'Two-step hints',
      'Vibration',
      'Sound',
    ]) {
      expect(find.text(text), findsOneWidget);
    }
    // Idioma e tema usam o mesmo rótulo para "do sistema".
    expect(find.text('System default'), findsNWidgets(2));
    Switch sw(String name) =>
        tester.widget<Switch>(find.byKey(SettingsScreen.switchKey(name)));
    expect(sw('highlightErrors').value, isTrue);
    expect(sw('highlightSameNumbers').value, isTrue);
    expect(sw('highlightUnits').value, isTrue);
    expect(sw('highlightConflicts').value, isFalse);
    expect(sw('numberFirst').value, isFalse);
    expect(sw('twoStepHints').value, isFalse);
    expect(sw('sound').value, isFalse);
  });

  testWidgets('alternar uma opção salva a configuração', (tester) async {
    final h = await openSettings(tester);
    await tester.tap(find.byKey(SettingsScreen.switchKey('sound')));
    await tester.pumpAndSettle();
    expect(h.settingsRepo.stored.sound, isTrue);
    await tester.tap(find.text('Show timer'));
    await tester.pumpAndSettle();
    expect(h.settingsRepo.stored.showTimer, isFalse);
  });

  testWidgets('os dois destaques desligam em separado', (tester) async {
    final h = await openSettings(tester);
    await tester.tap(find.text('Highlight matching numbers'));
    await tester.pumpAndSettle();
    expect(h.settingsRepo.stored, const Settings(highlightSameNumbers: false));
    await tester.tap(find.text('Highlight row, column and box'));
    await tester.pumpAndSettle();
    expect(
      h.settingsRepo.stored,
      const Settings(highlightSameNumbers: false, highlightUnits: false),
    );
  });

  testWidgets('trocar o tema aplica o tema escuro', (tester) async {
    final h = await openSettings(tester);
    await tester.tap(find.byKey(SettingsScreen.themeKey(AppTheme.dark)));
    await tester.pumpAndSettle();
    expect(h.settingsRepo.stored.theme, AppTheme.dark);
    final context = tester.element(find.byType(SettingsScreen));
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  testWidgets('trocar o idioma muda os textos na hora', (tester) async {
    final h = await openSettings(tester);
    await tester.tap(find.byKey(SettingsScreen.languageKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('language-portugueseBrazil')));
    await tester.pumpAndSettle();
    expect(h.settingsRepo.stored.language, AppLanguage.portugueseBrazil);
    expect(find.text('Configurações'), findsOneWidget);
    expect(find.text('Destacar erros'), findsOneWidget);
  });
}
