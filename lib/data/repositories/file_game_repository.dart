import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';
import 'dart:isolate';

import 'package:sudoku/data/codecs/game_session_codec.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';

/// Guarda a partida num único arquivo JSON no diretório de documentos do app.
///
/// - **Atômico:** escreve num arquivo temporário e renomeia, para que uma
///   interrupção no meio não deixe um arquivo pela metade.
/// - **Em fila:** gravações e remoções rodam uma de cada vez, na ordem em que
///   foram pedidas. Gravações que chegam enquanto outra está em andamento se
///   juntam: só a foto mais recente é gravada ("último vence"), e todas as
///   chamadas recebem o resultado dela. Uma remoção descarta as gravações que
///   ainda não começaram (AR-01, AR-02).
/// - **Nada se perde em silêncio:** um arquivo que não dá para ler (corrompido,
///   incoerente ou de uma versão mais nova do app) é renomeado para
///   [unreadableFileName] em vez de apagado, e o app segue sem partida salva
///   (AR-03). Se a leitura falhar por erro de E/S, a primeira gravação guarda
///   uma cópia do arquivo antigo antes de substituí-lo.
class FileGameRepository implements GameRepository {
  new(this._directory);

  static const fileName = 'saved_game.json';
  static const unreadableFileName = 'saved_game.unreadable.json';

  final Directory _directory;

  /// Fim da fila de operações.
  Future<void> _tail = Future<void>.syncValue(null);

  /// Foto esperando para ser gravada e quem espera por ela.
  GameSession? _pending;
  Completer<Result<void>>? _pendingDone;

  /// A última leitura falhou por E/S: o arquivo pode estar intacto.
  bool _loadFailed = false;
  var _tempCounter = 0;

  File get _file => File('${_directory.path}/$fileName');

  File get _unreadable => File('${_directory.path}/$unreadableFileName');

  @override
  Future<Result<GameSession?>> load() => _enqueue(() async {
    final String text;
    try {
      if (!_file.existsSync()) return const Ok(null);
      text = await _file.readAsString();
    } on Object catch (e, st) {
      _log('leitura falhou', e, st);
      _loadFailed = true;
      return Err(e, st);
    }
    _loadFailed = false;
    try {
      return Ok(GameSessionCodec.decode(jsonDecode(text)));
    } on Object catch (e, st) {
      _log('arquivo salvo ilegível; guardado à parte', e, st);
      await _moveAside();
      return const Ok(null);
    }
  });

  @override
  Future<Result<void>> save(GameSession session) {
    _pending = session;
    final done = _pendingDone;
    if (done != null) return done.future; // já há uma gravação na fila
    final completer = _pendingDone = Completer<Result<void>>();
    unawaited(
      _enqueue(() async {
        final snapshot = _pending;
        final waiting = _pendingDone;
        _pending = null;
        _pendingDone = null;
        // Uma remoção pedida depois desta gravação já a cancelou.
        if (snapshot == null || waiting == null) return;
        waiting.complete(await _write(snapshot));
      }),
    );
    return completer.future;
  }

  @override
  Future<Result<void>> clear() {
    // As gravações que ainda não começaram são mais antigas que a remoção.
    _pending = null;
    _pendingDone?.complete(const Ok(null));
    _pendingDone = null;
    return _enqueue(() async {
      try {
        if (_file.existsSync()) await _file.delete();
        return const Ok(null);
      } on Object catch (e, st) {
        _log('remoção falhou', e, st);
        return Err(e, st);
      }
    });
  }

  Future<Result<void>> _write(GameSession session) async {
    final temp = File(
      '${_directory.path}/$fileName.${pid}_${_tempCounter++}.tmp',
    );
    try {
      await _directory.create(recursive: true);
      if (_loadFailed) {
        await _moveAside();
        _loadFailed = false;
      }
      final text = await _encode(session);
      await temp.writeAsString(text, flush: true);
      await temp.rename(_file.path);
      return const Ok(null);
    } on Object catch (e, st) {
      _log('gravação falhou', e, st);
      try {
        if (temp.existsSync()) await temp.delete();
      } on Object catch (_) {
        // O temporário órfão não atrapalha a próxima gravação.
      }
      return Err(e, st);
    }
  }

  /// Converte a partida em texto num Isolate, para uma partida com histórico
  /// longo não travar a interface. Estático: a função enviada ao Isolate só
  /// pode levar a sessão, não o repositório.
  static Future<String> _encode(GameSession session) =>
      Isolate.run(() => jsonEncode(GameSessionCodec.encode(session)));

  /// Renomeia o arquivo atual para [unreadableFileName], substituindo uma
  /// cópia anterior.
  Future<void> _moveAside() async {
    try {
      if (_file.existsSync()) await _file.rename(_unreadable.path);
    } on Object catch (e, st) {
      _log('não foi possível guardar o arquivo ilegível', e, st);
    }
  }

  Future<T> _enqueue<T>(Future<T> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  static void _log(String message, Object error, StackTrace st) =>
      developer.log(message, name: 'sudoku.data', error: error, stackTrace: st);
}
