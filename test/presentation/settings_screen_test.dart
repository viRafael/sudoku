import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/presentation/screens/settings_screen.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';

import '../support/app_harness.dart';

Future<Harness> openSettings(
  WidgetTester tester, {
  Color? wallpaperColor,
}) async {
  final h = Harness(wallpaperColor: wallpaperColor);
  await h.pump(tester);
  // Tela alta, para a lista inteira aparecer sem rolar.
  tester.view.physicalSize = const Size(390, 1600);
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Settings'));
  await tester.pumpAndSettle();
  return h;
}

void main() {
  testWidgets('as licenças das bibliotecas abrem e voltam', (tester) async {
    LicenseRegistry.addLicense(
      () => Stream.value(
        const LicenseEntryWithLineBreaks(['pacote_x'], 'Texto da licença'),
      ),
    );
    addTearDown(LicenseRegistry.reset);
    await openSettings(tester);
    await tester.tap(find.byKey(SettingsScreen.licensesKey));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
    await tester.tap(find.text('pacote_x'));
    await tester.pumpAndSettle();
    expect(find.text('Texto da licença'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byKey(SettingsScreen.licensesKey), findsOneWidget);
  });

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
      'Explain hints before the number',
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
    expect(sw('explainHints').value, isTrue);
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

  testWidgets('sem cor do sistema, a opção de cores não aparece', (
    tester,
  ) async {
    await openSettings(tester);
    expect(find.text('Wallpaper colors'), findsNothing);
  });

  testWidgets('cores do papel de parede: opcionais e aplicadas na hora', (
    tester,
  ) async {
    final h = await openSettings(tester, wallpaperColor: Colors.green);
    SudokuTokens tokens() =>
        SudokuTokens.of(tester.element(find.byType(SettingsScreen)));
    expect(tokens().surface, SudokuTokens.light.surface);
    await tester.tap(find.text('Wallpaper colors'));
    await tester.pumpAndSettle();
    expect(h.settingsRepo.stored.dynamicColors, isTrue);
    expect(tokens().accent, isNot(SudokuTokens.light.accent));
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
