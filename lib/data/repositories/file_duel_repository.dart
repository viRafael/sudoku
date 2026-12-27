import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:sudoku/data/codecs/duels_codec.dart';
import 'package:sudoku/data/repositories/file_game_repository.dart';
import 'package:sudoku/data/repositories/json_file_store.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/repositories/duel_repository.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';

/// Guarda os duelos em [fileName] e o tabuleiro em andamento em [gameFileName],
/// no mesmo formato da partida normal.
class FileDuelRepository implements DuelRepository {
  new(Directory directory)
    : game = FileGameRepository(directory, name: gameFileName),
      _store = JsonFileStore(
        directory,
        fileName,
        encode: (book) async => jsonEncode(DuelsCodec.encode(book)),
        decode: (text) => DuelsCodec.decode(jsonDecode(text)),
        whenUnreadable: () => DuelBook(restarted: true),
      );

  static const fileName = 'duels.json';
  static const gameFileName = 'duel_game.json';

  final JsonFileStore<DuelBook> _store;

  @override
  final GameRepository game;

  @override
  Future<Result<DuelBook>> load() async {
    final result = await _store.load();
    if (result case Ok(value: final book?) when book.restarted) {
      // O início também lê os duelos: o aviso precisa durar até a tela deles.
      await _store.update((current) => current ?? book);
    }
    return switch (result) {
      Ok(:final value) => Ok(value ?? DuelBook()),
      Err(:final error, :final stackTrace) => Err(error, stackTrace),
    };
  }

  @override
  Future<Result<DuelBook>> update(
    FutureOr<DuelBook> Function(DuelBook current) change,
  ) async {
    late DuelBook next;
    final result = await _store.update(
      (current) async => next = await change(current ?? DuelBook()),
    );
    return switch (result) {
      Ok() => Ok(next),
      Err(:final error, :final stackTrace) => Err(error, stackTrace),
    };
  }
}
