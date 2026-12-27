import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:sudoku/data/codecs/game_session_codec.dart';
import 'package:sudoku/data/repositories/json_file_store.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';

/// Guarda a partida em andamento em [fileName]. A gravação atômica, a fila e a
/// cópia do arquivo ilegível são do [JsonFileStore].
class FileGameRepository implements GameRepository {
  new(Directory directory)
    : _store = JsonFileStore(
        directory,
        fileName,
        encode: _encode,
        decode: (text) => GameSessionCodec.decode(jsonDecode(text)),
      );

  static const fileName = 'saved_game.json';
  static const unreadableFileName = 'saved_game.unreadable.json';

  final JsonFileStore<GameSession> _store;

  @override
  Future<Result<GameSession?>> load() => _store.load();

  @override
  Future<Result<void>> save(GameSession session) => _store.save(session);

  @override
  Future<Result<void>> clear() => _store.clear();

  /// Converte a partida em texto num Isolate, para uma partida com histórico
  /// longo não travar a interface. Estático: a função enviada ao Isolate só
  /// pode levar a sessão, não o repositório.
  static Future<String> _encode(GameSession session) =>
      Isolate.run(() => jsonEncode(GameSessionCodec.encode(session)));
}
