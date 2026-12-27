import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/entities/duel_code.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/services/boot_clock.dart';
import 'package:sudoku/domain/services/duel_codec.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/screens/duel_game_scope.dart';
import 'package:sudoku/presentation/screens/duel_page.dart';
import 'package:sudoku/presentation/screens/duel_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/screens/stats_screen.dart';
import 'package:sudoku/presentation/widgets/game_toolbar.dart';
import 'package:sudoku/presentation/widgets/qr_view.dart';
import 'package:sudoku/presentation/widgets/sudoku_board.dart';

import '../support/app_harness.dart';
import '../support/fakes.dart';

const _pt = Settings(language: AppLanguage.portugueseBrazil);
const _id = '3a9107c45e22b86d';

/// Um convite do formato 2, com a conferência certa.
const _newerCode = 'SUDOKU:EEAACAQDAQCQMBYIBEFAXCBZ3P4A';

DuelResult _result(int seconds, {int mistakes = 0, bool gaveUp = false}) =>
    DuelResult(
      time: Duration(seconds: seconds),
      mistakes: mistakes,
      gaveUp: gaveUp,
    );

Duel _duel({
  String id = _id,
  DuelRole role = DuelRole.host,
  DuelResult? mine,
  DuelResult? theirs,
  DuelScore score = (mine: 0, theirs: 0),
  bool unseen = false,
}) => Duel(
  id: id,
  role: role,
  level: Difficulty.hard,
  givens: puzzleGivens,
  mine: mine,
  theirs: theirs,
  score: score,
  unseen: unseen,
);

String _inviteText([String id = 'b00000000000000b']) => DuelCodec.encode(
  DuelInvite(id, level: Difficulty.hard, givens: puzzleGivens),
);

Future<void> _tap(WidgetTester tester, Key key) async {
  // A lista só monta o que está perto da tela.
  if (find.byKey(key).evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      find.byKey(key),
      200,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 20));
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  /// O que está copiado no celular.
  String? clipboard;

  setUp(() {
    clipboard = null;
    TestWidgetsFlutterBinding.ensureInitialized();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Future<Object?> handle(MethodCall call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard = (call.arguments as Map)['text'] as String;
      }
      if (call.method == 'Clipboard.getData' && clipboard != null) {
        return {'text': clipboard};
      }
      return null;
    }

    const channel = SystemChannels.platform;
    messenger.setMockMethodCallHandler(channel, handle);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  });

  Future<Harness> open(
    WidgetTester tester, {
    List<Duel> duels = const [],
    Settings settings = _pt,
  }) async {
    final h = Harness(settings: settings);
    h.duelRepo.book = DuelBook(
      duels: duels,
      used: {
        for (final d in duels)
          if (d.state != DuelState.ready) d.id,
      },
    );
    await h.pump(tester);
    await _tap(tester, HomeScreen.duelKey);
    expect(find.byType(DuelScreen), findsOneWidget);
    return h;
  }

  Future<void> paste(WidgetTester tester, String? text) async {
    clipboard = text;
    await _tap(tester, DuelScreen.pasteKey);
  }

  GameController game(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(GameScreen)))
          .read(gameControllerProvider.notifier);

  /// Do convite na tela até o tabuleiro aberto.
  Future<void> play(WidgetTester tester, Harness h) async {
    await _tap(tester, DuelPage.readyKey);
    expect(find.byKey(DuelGameScope.countdownKey), findsOneWidget);
    await h.wait(tester, Duel.countdown);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(GameScreen), findsOneWidget);
  }

  Future<void> solve(WidgetTester tester) async {
    final controller = game(tester);
    for (var i = 0; i < 81; i++) {
      if (puzzleGivens[i] != 0) continue;
      controller
        ..selectCell(i)
        ..inputNumber(puzzleSolution[i]);
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  group('convite', () {
    testWidgets('criar, enviar e copiar', (tester) async {
      final h = await open(tester);
      await _tap(tester, DuelScreen.createKey(Difficulty.expert));
      expect(find.text('Convite · Especialista'), findsOneWidget);
      await _tap(tester, DuelPage.sendKey);
      final id = h.duelRepo.book.duels.single.id;
      final message = h.sharer.sent.single;
      expect(
        message,
        startsWith(
          'Duelo de Sudoku, nível Especialista. Copie esta mensagem e cole no '
          'app, em Duelo.\nSUDOKU:',
        ),
      );
      expect(message.length, lessThan(300));
      expect(DuelCodec.decode(message).id, id);
      await _tap(tester, DuelPage.copyKey);
      expect(clipboard, message);
    });

    testWidgets('se o envio falhar, a mensagem é copiada', (tester) async {
      final h = await open(tester, duels: [_duel()]);
      h.sharer.fail = true;
      await _tap(tester, DuelScreen.duelKey(_id));
      await _tap(tester, DuelPage.sendKey);
      expect(clipboard, contains('SUDOKU:'));
      expect(find.textContaining('Mensagem copiada'), findsOneWidget);
    });

    testWidgets('avisa das regras e das 24 horas antes de começar', (
      tester,
    ) async {
      await open(tester);
      await paste(tester, 'Oi!\n${_inviteText()}');
      expect(find.text('Duelo · Difícil'), findsOneWidget);
      expect(find.byKey(DuelPage.sendKey), findsNothing);
      for (final text in ['24 horas', 'desistência', 'Dicas e pausa', 'uma']) {
        expect(find.textContaining(text), findsWidgets, reason: text);
      }
      expect(find.byType(SudokuBoard), findsNothing);
      expect(find.byKey(DuelPage.readyKey), findsOneWidget);
    });

    testWidgets('escanear abre o convite; voltar e negar não travam', (
      tester,
    ) async {
      final h = await open(tester);
      await _tap(tester, DuelScreen.scanKey);
      expect(find.byType(DuelScreen), findsOneWidget);
      h.scanner.fail = true;
      await _tap(tester, DuelScreen.scanKey);
      expect(find.textContaining('Não deu para usar a câmera'), findsOneWidget);
      h.scanner
        ..fail = false
        ..text = _inviteText();
      await _tap(tester, DuelScreen.scanKey);
      expect(find.byKey(DuelPage.readyKey), findsOneWidget);
      expect(find.byType(QrView), findsNothing);
    });

    testWidgets('o QR do convite tem o mesmo código da mensagem', (
      tester,
    ) async {
      final h = await open(tester, duels: [_duel()]);
      await _tap(tester, DuelScreen.duelKey(_id));
      final text = tester.widget<QrView>(find.byType(QrView)).text;
      await _tap(tester, DuelPage.sendKey);
      expect(h.sharer.sent.single, endsWith(text));
    });

    testWidgets('revanche dupla: fica a minha e mostra o código', (
      tester,
    ) async {
      final mine = Duel(
        id: '0' * 16,
        role: DuelRole.host,
        level: Difficulty.hard,
        givens: puzzleGivens,
        previous: _id,
        mine: _result(50),
      );
      await open(
        tester,
        duels: [
          _duel(mine: _result(9), theirs: _result(8)),
          mine,
        ],
      );
      String rematch({required bool started}) => DuelCodec.encode(
        DuelRematch(
          'f' * 16,
          level: Difficulty.hard,
          givens: puzzleGivens,
          previous: DuelReport(_id, fromHost: false, result: _result(8)),
          started: started,
        ),
      );
      await paste(tester, rematch(started: true));
      expect(find.textContaining('revanches diferentes'), findsOneWidget);
      await paste(tester, rematch(started: false));
      expect(find.textContaining('Vale a sua'), findsOneWidget);
      expect(find.byKey(DuelPage.sendRematchKey), findsOneWidget);
    });

    testWidgets('cada código ruim tem a sua mensagem', (tester) async {
      final h = await open(
        tester,
        duels: [
          _duel(),
          _duel(id: 'a' * 16, mine: _result(9), theirs: _result(8)),
        ],
      );
      final invite = _inviteText();
      final two = List.of(puzzleGivens)..fillRange(0, 27, 0);
      String report(String id, int seconds) => DuelCodec.encode(
        DuelReport(id, fromHost: false, result: _result(seconds)),
      );
      final before = h.duelRepo.book;
      const lost = 'Não encontrei um código válido. Copie a mensagem inteira.';
      for (final (text, message) in [
        (null, lost),
        ('', lost),
        ('qualquer coisa', lost),
        ('x' * 1000000, lost),
        (invite.substring(0, 60), lost),
        (invite.replaceFirst('CEB', 'CEC'), lost),
        (
          DuelCodec.encode(
            DuelInvite('c' * 16, level: Difficulty.easy, givens: two),
          ),
          'Este convite tem um tabuleiro inválido. Peça outro.',
        ),
        (_inviteText(_id), 'Este código é seu. Envie para a outra pessoa.'),
        (
          report('d' * 16, 10),
          'Este resultado é de um duelo que não está neste aparelho.',
        ),
        (
          report('a' * 16, 10),
          'Este duelo já tem um resultado. Vale o primeiro.',
        ),
      ]) {
        await paste(tester, text);
        expect(find.text(message), findsOneWidget, reason: message);
        expect(find.byType(DuelScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      expect(h.duelRepo.book, before);
    });

    testWidgets('código de versão mais nova', (tester) async {
      await open(tester);
      await paste(tester, _newerCode);
      expect(
        find.text(
          'Este código foi criado numa versão mais nova. Atualize o app.',
        ),
        findsOneWidget,
      );
    });
  });

  group('partida', () {
    testWidgets('contagem sem o tabuleiro, lida pelo leitor de tela', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final h = await open(tester);
      await paste(tester, _inviteText());
      await _tap(tester, DuelPage.readyKey);
      for (final n in [3, 2, 1]) {
        expect(find.text('$n'), findsOneWidget);
        expect(find.byType(SudokuBoard), findsNothing);
        expect(
          find.bySemanticsLabel(RegExp('Duelo · Difícil. Começa em $n')),
          findsOneWidget,
        );
        await h.wait(tester, const Duration(seconds: 1));
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.byType(SudokuBoard), findsOneWidget);
      expect(find.text('00:00'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('sem pausa e sem dica, nem com o app escondido', (
      tester,
    ) async {
      final h = await open(tester);
      await paste(tester, _inviteText());
      await play(tester, h);
      expect(find.byKey(GameScreen.pauseKey), findsNothing);
      expect(find.byKey(GameToolbar.hintKey), findsNothing);
      expect(find.byKey(GameScreen.settingsKey), findsNothing);
      final controller = game(tester)..hint();
      expect(
        ProviderScope.containerOf(tester.element(find.byType(GameScreen)))
            .read(gameControllerProvider)!
            .hint,
        isNull,
      );
      expect(controller.isRunning, isTrue);
      // Um minuto fora do app: o relógio do app para, o do aparelho não.
      [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pump();
      h.bootClock.advance(const Duration(minutes: 1));
      [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ].forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(SudokuBoard), findsOneWidget);
      expect(controller.elapsed, const Duration(minutes: 1));
      await h.wait(tester, const Duration(seconds: 1));
      expect(find.text('01:01'), findsOneWidget);
    });

    testWidgets('aviso de erro ligado, sem mudar a configuração', (
      tester,
    ) async {
      final settings = _pt.copyWith(highlightErrors: false);
      final h = await open(tester, settings: settings);
      await paste(tester, _inviteText());
      await play(tester, h);
      game(tester)
        ..selectCell(2)
        ..inputNumber(1);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(GameScreen.mistakesKey), findsOneWidget);
      expect(h.feedback.mistakes, 1);
      expect(h.settingsRepo.stored, settings);
      await solve(tester);
      expect(h.settingsRepo.stored, settings);
      expect(h.duelRepo.book.duels.single.mine!.mistakes, 1);
    });

    testWidgets('sair avisa, e o início mostra o duelo correndo', (
      tester,
    ) async {
      final h = await open(tester);
      await paste(tester, _inviteText());
      await play(tester, h);
      game(tester)
        ..selectCell(2)
        ..inputNumber(4);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(
        find.text('Você saiu do duelo, mas o tempo continua correndo.'),
        findsOneWidget,
      );
      expect(find.text('Duelo em andamento'), findsOneWidget);
      expect(find.text('Difícil · o tempo está correndo'), findsOneWidget);
      h.bootClock.advance(const Duration(minutes: 2));
      await _tap(tester, HomeScreen.continueDuelKey);
      expect(find.byType(GameScreen), findsOneWidget);
      expect(find.text('02:00'), findsOneWidget);
      final session = ProviderScope.containerOf(
        tester.element(find.byType(GameScreen)),
      ).read(gameControllerProvider)!.session;
      expect(session.board[2].value, 4);
    });

    testWidgets('fechar o app na contagem usa a tentativa', (tester) async {
      final h = await open(tester);
      await paste(tester, _inviteText());
      await _tap(tester, DuelPage.readyKey);
      expect(find.byKey(DuelGameScope.countdownKey), findsOneWidget);
      // Fecha e abre dois minutos depois.
      await tester.pumpWidget(const SizedBox());
      h.bootClock.advance(const Duration(minutes: 2));
      await h.pump(tester);
      expect(find.text('Duelo em andamento'), findsOneWidget);
      await _tap(tester, HomeScreen.duelKey);
      await paste(tester, _inviteText());
      expect(find.byType(GameScreen), findsOneWidget);
      expect(find.byKey(DuelGameScope.countdownKey), findsNothing);
      expect(h.duelRepo.book.duels, hasLength(1));
    });

    testWidgets('a contagem nunca mostra zero', (tester) async {
      final h = await open(tester);
      await paste(tester, _inviteText());
      await _tap(tester, DuelPage.readyKey);
      // Reabre com menos de um milésimo de segundo faltando.
      await tester.pumpWidget(const SizedBox());
      h.bootClock.advance(Duel.countdown - const Duration(microseconds: 400));
      await h.pump(tester);
      await _tap(tester, HomeScreen.continueDuelKey);
      expect(find.text('1'), findsOneWidget);
      const tick = Duration(milliseconds: 100);
      h.clock.advance(tick);
      h.bootClock.advance(tick);
      await tester.pump(tick);
      expect(find.byType(SudokuBoard), findsOneWidget);
      expect(find.byKey(DuelGameScope.countdownKey), findsNothing);
    });

    testWidgets('com movimento reduzido, os números trocam sem animação', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final h = await open(tester);
      await paste(tester, _inviteText());
      await _tap(tester, DuelPage.readyKey);
      expect(find.text('3'), findsOneWidget);
      expect(find.byType(AnimatedSwitcher), findsNothing);
      await h.wait(tester, Duel.countdown);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(SudokuBoard), findsOneWidget);
    });

    testWidgets('desistir pede confirmação e conta uma derrota', (
      tester,
    ) async {
      final h = await open(tester);
      await paste(tester, _inviteText());
      await play(tester, h);
      await _tap(tester, GameScreen.giveUpKey);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.byType(GameScreen), findsOneWidget);
      await _tap(tester, GameScreen.giveUpKey);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Desistir'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Você desistiu'), findsOneWidget);
      expect(h.statsRepo.stored.duels.lost, 1);
      expect(h.statsRepo.stored[Difficulty.hard].completed, 0);
      expect(h.duelRepo.game.stored, isNull);
    });

    testWidgets('24 horas com o jogo aberto encerram o duelo', (tester) async {
      final h = await open(tester);
      await paste(tester, _inviteText());
      await play(tester, h);
      const almost = Duration(hours: 23, minutes: 59, seconds: 59);
      h.clock.advance(almost);
      h.bootClock.advance(almost);
      await tester.pump(almost);
      expect(find.byType(GameScreen), findsOneWidget);
      await h.wait(tester, const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Você desistiu'), findsOneWidget);
      expect(
        find.text('O duelo terminou 24 horas depois do início.'),
        findsOneWidget,
      );
      expect(h.statsRepo.stored.duels.lost, 1);
    });

    testWidgets('se o começo não puder ser gravado, nada começa', (
      tester,
    ) async {
      final h = await open(tester);
      await paste(tester, _inviteText());
      h.duelRepo.fail = true;
      await _tap(tester, DuelPage.readyKey);
      expect(find.byKey(DuelGameScope.countdownKey), findsNothing);
      expect(
        find.text('Não deu para começar. Sua tentativa continua valendo.'),
        findsOneWidget,
      );
      expect(h.duelRepo.book.used, isEmpty);
    });
  });

  group('resultado', () {
    testWidgets('do jogo ao placar, sem somar nos níveis', (tester) async {
      final h = await open(tester);
      await paste(tester, _inviteText());
      await play(tester, h);
      await h.wait(tester, const Duration(seconds: 30));
      await solve(tester);
      expect(find.byType(DuelPage), findsOneWidget);
      expect(find.text('00:30'), findsWidgets);
      final sent = DuelCodec.encode(
        DuelReport(
          'b00000000000000b',
          fromHost: true,
          result: _result(41, mistakes: 2),
        ),
      );
      clipboard = sent;
      await _tap(tester, DuelPage.pasteKey);
      expect(find.text('Você venceu'), findsOneWidget);
      expect(find.text('00:41 · 2 erros'), findsOneWidget);
      expect(find.text('Placar 1 a 0'), findsOneWidget);
      expect(h.statsRepo.stored.duels.won, 1);
      expect(h.statsRepo.stored[Difficulty.hard], LevelStats.empty);
      await _tap(tester, DuelPage.homeKey);
      await _tap(tester, HomeScreen.statsKey);
      await tester.scrollUntilVisible(find.byKey(StatsScreen.duelsKey), 200);
      expect(find.text('Vitórias'), findsOneWidget);
      expect(find.text('Melhor tempo · Difícil'), findsOneWidget);
      expect(find.text('00:30'), findsOneWidget);
    });

    final cases = [
      (
        a: _result(100),
        b: _result(101, mistakes: 2),
        pt: ('Você venceu', 'A outra pessoa venceu'),
        en: ('You won', 'The other person won'),
        score: ('1 a 0', '0 a 1'),
      ),
      (
        a: _result(100),
        b: _result(100),
        pt: ('Empate', 'Empate'),
        en: ("It's a draw", "It's a draw"),
        score: null,
      ),
      (
        a: _result(5, gaveUp: true),
        b: _result(900),
        pt: ('A outra pessoa venceu', 'Você venceu'),
        en: ('The other person won', 'You won'),
        score: ('0 a 1', '1 a 0'),
      ),
      (
        a: _result(5, gaveUp: true),
        b: _result(9, gaveUp: true),
        pt: ('Ninguém terminou', 'Ninguém terminou'),
        en: ('Nobody finished', 'Nobody finished'),
        score: null,
      ),
    ];
    for (final (i, c) in cases.indexed) {
      for (final isPt in [true, false]) {
        testWidgets('texto dos dois lados: caso $i, ${isPt ? 'pt' : 'en'}', (
          tester,
        ) async {
          final settings = isPt
              ? _pt
              : const Settings(language: AppLanguage.english);
          final texts = isPt ? c.pt : c.en;
          for (final (duel, headline, score) in [
            (_duel(mine: c.a, theirs: c.b), texts.$1, c.score?.$1),
            (
              _duel(role: DuelRole.guest, mine: c.b, theirs: c.a),
              texts.$2,
              c.score?.$2,
            ),
          ]) {
            // Encerrado pelo prazo e ainda não visto: aparece na lista.
            await tester.pumpWidget(const SizedBox());
            await open(
              tester,
              duels: [duel.copyWith(unseen: true)],
              settings: settings,
            );
            await _tap(tester, DuelScreen.duelKey(_id));
            expect(find.text(headline), findsOneWidget);
            final prefix = isPt ? 'Placar ' : 'Score ';
            if (score == null) {
              expect(find.textContaining(prefix), findsNothing);
            } else {
              expect(
                find.text(
                  prefix + (isPt ? score : score.replaceFirst(' a ', ' to ')),
                ),
                findsOneWidget,
              );
            }
          }
        });
      }
    }

    testWidgets('quem terminou primeiro vê o convite sem o tempo do outro', (
      tester,
    ) async {
      await open(tester, duels: [_duel(theirs: _result(754))]);
      await _tap(tester, DuelScreen.duelKey(_id));
      expect(find.textContaining('A outra pessoa já terminou'), findsOneWidget);
      expect(find.textContaining('12:34'), findsNothing);
    });

    testWidgets('a mensagem do resultado não diz o tempo', (tester) async {
      final h = await open(tester, duels: [_duel(mine: _result(754))]);
      await _tap(tester, DuelScreen.duelKey(_id));
      expect(find.text('12:34'), findsOneWidget);
      await _tap(tester, DuelPage.sendKey);
      expect(h.sharer.sent.single, isNot(contains('12:34')));
      expect(
        DuelCodec.decode(h.sharer.sent.single),
        DuelReport(_id, fromHost: true, result: _result(754)),
      );
    });

    testWidgets('revanche: mesmo nível, placar e o resultado junto', (
      tester,
    ) async {
      final h = await open(
        tester,
        duels: [_duel(mine: _result(754), unseen: true, theirs: _result(900))],
      );
      await _tap(tester, DuelScreen.duelKey(_id));
      await _tap(tester, DuelPage.rematchKey);
      expect(find.text('Revanche · Difícil'), findsOneWidget);
      await _tap(tester, DuelPage.sendKey);
      await tester.scrollUntilVisible(
        find.text('Placar 1 a 0'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      final code = DuelCodec.decode(h.sharer.sent.single) as DuelRematch;
      expect(h.sharer.sent.single, startsWith('Revanche de Sudoku'));
      expect(code.previous.id, _id);
      expect(code.previous.result, _result(754));
    });
  });

  group('lista', () {
    testWidgets('aguardando, removível e sem histórico', (tester) async {
      final finished = 'f' * 16;
      final h = await open(
        tester,
        duels: [
          _duel(mine: _result(754)),
          _duel(id: finished, mine: _result(1), theirs: _result(2)),
        ],
      );
      expect(find.text('Aguardando resultado'), findsOneWidget);
      expect(find.text('12:34'), findsOneWidget);
      expect(find.byKey(DuelScreen.duelKey(finished)), findsNothing);
      await _tap(tester, DuelScreen.removeKey(_id));
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Tirar da lista'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Aguardando resultado'), findsNothing);
      expect(h.duelRepo.book.used, contains(_id));
    });

    testWidgets('arquivo ilegível avisa uma vez', (tester) async {
      final h = Harness(settings: _pt);
      h.duelRepo.book = DuelBook(restarted: true);
      await h.pump(tester);
      await _tap(tester, HomeScreen.duelKey);
      expect(find.textContaining('a lista recomeçou'), findsOneWidget);
      expect(h.duelRepo.book.restarted, isFalse);
      await tester.pumpWidget(const SizedBox());
      await h.pump(tester);
      await _tap(tester, HomeScreen.duelKey);
      expect(find.textContaining('a lista recomeçou'), findsNothing);
    });

    testWidgets('outro duelo em andamento impede começar', (tester) async {
      final h = await open(tester, duels: [_duel()]);
      h.duelRepo.book = h.duelRepo.book.put(
        _duel(id: 'e' * 16).copyWith(
          timer: () => DuelTimer.startAfter(
            Duel.countdown,
            BootReading(
              wall: h.bootClock.wall,
              boot: h.bootClock.boot,
              bootCount: h.bootClock.bootCount,
            ),
          ),
        ),
      );
      await _tap(tester, DuelScreen.duelKey(_id));
      await _tap(tester, DuelPage.readyKey);
      expect(find.textContaining('Termine o duelo em andamento'), findsOne);
      expect(h.duelRepo.book[_id]!.state, DuelState.ready);
    });
  });

  testWidgets('o início só lê os duelos depois do primeiro quadro', (
    tester,
  ) async {
    final h = Harness();
    // Sem deixar passar nenhum quadro além do primeiro.
    int? loadsAtFirstFrame;
    tester.binding.addPostFrameCallback((_) {
      loadsAtFirstFrame ??= h.duelRepo.loads;
    });
    await h.pump(tester);
    expect(loadsAtFirstFrame, 0);
    expect(h.duelRepo.loads, greaterThan(0));
  });

  // Overflow falha o teste.
  for (final language in [AppLanguage.english, AppLanguage.portugueseBrazil]) {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      testWidgets('fonte 2× em 360×720: ${language.name}, ${theme.name}', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final h = Harness(
          saved: newSession(),
          settings: Settings(language: language, theme: theme),
        );
        h.duelRepo.book = DuelBook(
          duels: [
            _duel(
              id: '1' * 16,
              mine: const DuelResult(
                time: Duration(hours: 10, minutes: 12, seconds: 34),
                mistakes: 255,
                approximate: true,
              ),
            ),
            _duel(score: (mine: 12, theirs: 10)),
            _duel(
              id: '2' * 16,
              unseen: true,
              mine: _result(86400, gaveUp: true),
              theirs: const DuelResult(
                time: Duration(hours: 23, minutes: 59, seconds: 59),
                mistakes: 255,
                approximate: true,
              ),
            ),
          ],
        );
        await h.pump(tester);
        tester.view.physicalSize = const Size(360, 720);
        await tester.pumpAndSettle();
        for (final id in ['1' * 16, '2' * 16]) {
          await _tap(tester, HomeScreen.duelKey);
          await _tap(tester, DuelScreen.duelKey(id));
          expect(find.byType(DuelPage), findsOneWidget);
          await _tap(tester, DuelPage.homeKey);
        }
        await _tap(tester, HomeScreen.duelKey);
        await _tap(tester, DuelScreen.duelKey(_id));
        await play(tester, h);
        await _tap(tester, GameScreen.giveUpKey);
        await tester.tapAt(const Offset(4, 4));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();
        expect(find.byKey(HomeScreen.continueDuelKey), findsOneWidget);
      });
    }
  }
}
