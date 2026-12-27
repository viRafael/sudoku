import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/codecs/game_session_codec.dart';
import 'package:sudoku/data/repositories/file_mode_repository.dart';
import 'package:sudoku/data/services/engine_mode_puzzles.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/usecases/start_new_game.dart';
import 'package:sudoku_engine/sudoku_engine.dart' show Trainer;

import '../support/fakes.dart';

void main() {
  test('o treino tem arquivo próprio e volta com a técnica', () async {
    final dir = await Directory.systemTemp.createTemp('modes');
    addTearDown(() => dir.delete(recursive: true));
    final games = FileModeRepository(dir).gameOf(GameMode.training);
    final started = (await StartNewGame(
      const EngineModePuzzles().training(HintTechnique.wWing),
      games,
    )(Difficulty.medium)).valueOrNull!;
    expect(started.technique, HintTechnique.wWing);
    expect(File('${dir.path}/modes/training.json').existsSync(), isTrue);
    final again = FileModeRepository(dir).gameOf(GameMode.training);
    expect((await again.load()).valueOrNull, started);
  });

  test('a partida normal continua sem campos novos', () {
    expect(
      GameSessionCodec.encode(newSession()).keys,
      isNot(contains('technique')),
    );
  });

  test('as técnicas do treino são as do motor', () {
    expect(
      [for (final t in HintTechnique.trainable) t.name],
      [for (final t in Trainer.techniques) t.name],
    );
  });
}
