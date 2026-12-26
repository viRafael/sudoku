// Capturas para a Play Store: 1080 x 1920, nos dois idiomas, com a partida de
// verdade. Fora de `test/` para não rodar no CI. Quem chama é o build.sh.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/usecases/toggle_note.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/hint_panel.dart';

import '../../test/support/app_harness.dart';
import '../../test/support/hint_boards.dart';

const _size = Size(1080, 1920);

Future<void> _loadFonts() async {
  final dir =
      '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
      'material_fonts';
  Future<ByteData> read(String file) async =>
      ByteData.sublistView(File('$dir/$file').readAsBytesSync());
  final roboto = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    roboto.addFont(read('Roboto-$weight.ttf'));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(read('MaterialIcons-Regular.otf'));
  await icons.load();
}

Future<void> _open(
  WidgetTester tester,
  Settings settings, [
  GameSession? game,
]) async {
  await Harness(saved: game, settings: settings).pump(tester);
  tester.view
    ..physicalSize = _size
    ..devicePixelRatio = 2.5;
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, String name) async {
  final view = tester.binding.renderViews.single;
  // A camada raiz já vem na escala do aparelho.
  // ignore: invalid_use_of_protected_member
  final layer = view.layer! as OffsetLayer;
  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & _size);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('${Platform.environment['STORE_OUT']}/$name.png')
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// Partida com algum tempo e com anotações que batem com o tabuleiro.
GameSession _played(GameSession game, Map<int, List<int>> notes) {
  var s = game.copyWith(elapsed: const Duration(minutes: 7, seconds: 42));
  for (final MapEntry(key: cell, value: numbers) in notes.entries) {
    for (final n in numbers) {
      s = const ToggleNote()(s, cell, n);
    }
  }
  return s;
}

GameSession _easyHint() => _played(pointingGame(), {
  2: [6, 8],
  10: [6, 7],
});

GameSession _hardHint() => _played(xyChainGame(), {
  2: [1, 2],
  5: [2, 8],
  20: [1, 6],
});

void main() {
  setUpAll(_loadFonts);

  for (final (tag, language) in const [
    ('pt-BR', AppLanguage.portugueseBrazil),
    ('en-US', AppLanguage.english),
  ]) {
    final light = Settings(language: language);
    final dark = Settings(language: language, theme: AppTheme.dark);

    testWidgets('$tag partida', (tester) async {
      await _open(tester, light, _hardHint());
      await tester.tap(find.byKey(HomeScreen.continueKey));
      await tester.pumpAndSettle();
      await tapCell(tester, 5);
      await tester.pumpAndSettle();
      await _shot(tester, '$tag/1_partida');
    });

    testWidgets('$tag dica', (tester) async {
      await _open(tester, light, _easyHint());
      await tester.tap(find.byKey(HomeScreen.continueKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(GameToolbar.hintKey));
      await tester.pumpAndSettle();
      await _shot(tester, '$tag/2_dica_onde_olhar');
      await tester.tap(find.byKey(HintPanel.nextKey));
      await tester.pumpAndSettle();
      await _shot(tester, '$tag/3_dica_por_que');
    });

    testWidgets('$tag dica difícil, tema escuro', (tester) async {
      await _open(tester, dark, _hardHint());
      await tester.tap(find.byKey(HomeScreen.continueKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(GameToolbar.hintKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(HintPanel.nextKey));
      await tester.pumpAndSettle();
      await _shot(tester, '$tag/4_dica_dificil_escuro');
    });

    testWidgets('$tag início e configurações', (tester) async {
      await _open(tester, light, _hardHint());
      await _shot(tester, '$tag/5_inicio');
      await tester.tap(find.byKey(HomeScreen.settingsKey));
      await tester.pumpAndSettle();
      await _shot(tester, '$tag/6_configuracoes');
    });
  }
}
