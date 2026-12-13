import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:sudoku/data/codecs/game_session_codec.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';

/// Guarda a partida num único arquivo JSON no diretório de documentos do app.
///
/// A gravação é atômica: escreve num arquivo temporário e renomeia, para que
/// uma interrupção no meio não deixe um arquivo pela metade. Um arquivo
/// corrompido é descartado e o app segue sem partida salva.
class FileGameRepository implements GameRepository {
  new(this._directory);

  static const fileName = 'saved_game.json';

  final Directory _directory;

  File get _file => File('${_directory.path}/$fileName');

  File get _temp => File('${_directory.path}/$fileName.tmp');

  @override
  Future<Result<GameSession?>> load() async {
    final String text;
    try {
      if (!_file.existsSync()) return const Ok(null);
      text = await _file.readAsString();
    } on Object catch (e, st) {
      _log('leitura falhou', e, st);
      return Err(e, st);
    }
    try {
      return Ok(GameSessionCodec.decode(jsonDecode(text)));
    } on Object catch (e, st) {
      // JSON inválido ou formato desconhecido: descarta.
      _log('arquivo salvo descartado', e, st);
      await _deleteQuietly();
      return const Ok(null);
    }
  }

  @override
  Future<Result<void>> save(GameSession session) async {
    try {
      await _directory.create(recursive: true);
      final text = jsonEncode(GameSessionCodec.encode(session));
      await _temp.writeAsString(text, flush: true);
      await _temp.rename(_file.path);
      return const Ok(null);
    } on Object catch (e, st) {
      _log('gravação falhou', e, st);
      return Err(e, st);
    }
  }

  @override
  Future<Result<void>> clear() async {
    try {
      if (_file.existsSync()) await _file.delete();
      if (_temp.existsSync()) await _temp.delete();
      return const Ok(null);
    } on Object catch (e, st) {
      _log('remoção falhou', e, st);
      return Err(e, st);
    }
  }

  Future<void> _deleteQuietly() async {
    try {
      if (_file.existsSync()) await _file.delete();
    } on Object catch (e, st) {
      _log('remoção do arquivo corrompido falhou', e, st);
    }
  }

  static void _log(String message, Object error, StackTrace st) =>
      developer.log(message, name: 'sudoku.data', error: error, stackTrace: st);
}
