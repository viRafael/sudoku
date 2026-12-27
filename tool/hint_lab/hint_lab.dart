import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/app/router.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';

import 'boards.dart';
import 'device_check.dart';

/// Troca a tela inicial pela que tem o botão das partidas de teste e o
/// controlador pelo que sabe abri-las. O resto do app é o oficial.
final List<Override> hintLabOverrides = [
  routerProvider.overrideWith((ref) {
    final router = createRouter(home: const HintLabHome());
    ref.onDispose(router.dispose);
    return router;
  }),
  gameControllerProvider.overrideWith(HintLabController.new),
];

class HintLabController extends GameController {
  /// Troca a partida em andamento por [session].
  void open(GameSession session) {
    pause();
    state = GameState(session: session.copyWith(isPaused: true));
    resume();
  }
}

/// A tela inicial de verdade, com dois botões embaixo.
class HintLabHome extends StatelessWidget {
  const new({super.key});

  static const buttonKey = Key('hint-lab');
  static const deviceKey = Key('device-check');
  static const title = 'Partidas de teste';

  static void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).scaffoldBackgroundColor,
    child: Column(
      children: [
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: const HomeScreen(),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrimaryButton(
                  key: buttonKey,
                  label: title,
                  onPressed: () => _open(context, const HintLabPage()),
                ),
                GhostButton(
                  key: deviceKey,
                  label: DeviceCheckPage.title,
                  onPressed: () => _open(context, const DeviceCheckPage()),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// A lista: uma partida por técnica e uma com um número errado.
class HintLabPage extends ConsumerWidget {
  const new({super.key});

  static const mistakeKey = Key('hint-lab-mistake');
  static Key techniqueKey(HintTechnique t) => Key('hint-lab-${t.name}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);

    void open(GameSession session) {
      (ref.read(gameControllerProvider.notifier) as HintLabController).open(
        session,
      );
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      router.go(Routes.game);
    }

    Widget row(Key key, String label, GameSession Function() game) => ListTile(
      key: key,
      title: Text(label, style: SudokuTokens.body.copyWith(color: t.ink)),
      trailing: Icon(Icons.chevron_right, color: t.inkMuted),
      onTap: () => open(game()),
    );

    return Scaffold(
      appBar: AppBar(title: const Text(HintLabHome.title)),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Text(
                  'Abra uma partida e toque em Dica: a primeira explicação é a '
                  'da técnica escolhida. A partida em andamento é substituída.',
                  style: SudokuTokens.caption.copyWith(color: t.inkMuted),
                ),
              ),
              for (final (k, technique) in HintTechnique.values.indexed)
                row(
                  techniqueKey(technique),
                  '${k + 1}. ${l.hintTechnique(technique.name)}'
                  '${_detail[technique] ?? ''}',
                  () => labGame(technique),
                ),
              row(mistakeKey, 'Extra. Número errado', labMistakeGame),
            ],
          ),
        ),
      ),
    );
  }

  /// As duas técnicas com o mesmo título.
  static const Map<HintTechnique, String> _detail = {
    HintTechnique.hiddenSingleBox: ' (bloco)',
    HintTechnique.hiddenSingleLine: ' (linha ou coluna)',
  };
}
