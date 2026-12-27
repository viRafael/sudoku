import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:io';

import 'package:sudoku/domain/core/result.dart';

/// Guarda um valor num único arquivo de texto da pasta do app.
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
///   `nome.unreadable.json` em vez de apagado, e o app segue como se não
///   houvesse nada salvo (AR-03). Se a leitura falhar por erro de E/S, a
///   primeira gravação guarda uma cópia do arquivo antigo antes de
///   substituí-lo.
class JsonFileStore<T extends Object> {
  new(
    this._directory,
    this.fileName, {
    required this._encode,
    required this._decode,
    this._whenUnreadable,
  });

  final Directory _directory;
  final String fileName;

  /// Texto do arquivo. Assíncrono para poder rodar num Isolate.
  final Future<String> Function(T value) _encode;

  /// Lança qualquer exceção se o texto não servir.
  final T Function(String text) _decode;

  /// Valor no lugar de um arquivo ilegível. Sem ele, é como não haver nada.
  final T Function()? _whenUnreadable;

  /// Nome da cópia de um arquivo ilegível: `x.json` vira `x.unreadable.json`.
  static String unreadableNameFor(String fileName) =>
      fileName.replaceFirst(RegExp(r'\.json$'), '.unreadable.json');

  /// Fim da fila de operações.
  Future<void> _tail = Future<void>.syncValue(null);

  /// Foto esperando para ser gravada e quem espera por ela.
  T? _pending;
  Completer<Result<void>>? _pendingDone;

  /// A última leitura falhou por E/S: o arquivo pode estar intacto.
  bool _loadFailed = false;
  var _tempCounter = 0;

  File get _file => File('${_directory.path}/$fileName');

  File get _unreadable =>
      File('${_directory.path}/${unreadableNameFor(fileName)}');

  Future<Result<T?>> load() => _enqueue(_read);

  /// Lê, aplica [change] ao valor atual (`null` se não houver) e grava, tudo
  /// num passo só da fila. Não grava se nada mudou nem se a leitura ou [change]
  /// falharem: a falha vira `Err`, nunca uma exceção.
  Future<Result<void>> update(FutureOr<T> Function(T? current) change) =>
      _enqueue(() async {
        switch (await _read()) {
          case Err(:final error, :final stackTrace):
            return Err(error, stackTrace);
          case Ok(value: final current):
            final T next;
            try {
              next = await change(current);
            } on Object catch (e, st) {
              _log('$fileName: atualização falhou', e, st);
              return Err(e, st);
            }
            return next == current ? const Ok(null) : await _write(next);
        }
      });

  Future<Result<T?>> _read() async {
    final List<int> bytes;
    try {
      if (!_file.existsSync()) return const Ok(null);
      bytes = await _file.readAsBytes();
    } on Object catch (e, st) {
      _log('$fileName: leitura falhou', e, st);
      _loadFailed = true;
      return Err(e, st);
    }
    _loadFailed = false;
    try {
      // Bytes que não são UTF-8 são conteúdo ilegível, não erro de E/S.
      return Ok(_decode(utf8.decode(bytes)));
    } on Object catch (e, st) {
      _log('$fileName ilegível; guardado à parte', e, st);
      await _moveAside();
      return Ok(_whenUnreadable?.call());
    }
  }

  Future<Result<void>> save(T value) {
    _pending = value;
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
        _log('$fileName: remoção falhou', e, st);
        return Err(e, st);
      }
    });
  }

  Future<Result<void>> _write(T value) async {
    final temp = File(
      '${_directory.path}/$fileName.${pid}_${_tempCounter++}.tmp',
    );
    try {
      await _directory.create(recursive: true);
      if (_loadFailed) {
        await _moveAside();
        _loadFailed = false;
      }
      final text = await _encode(value);
      await temp.writeAsString(text, flush: true);
      await temp.rename(_file.path);
      return const Ok(null);
    } on Object catch (e, st) {
      _log('$fileName: gravação falhou', e, st);
      try {
        if (temp.existsSync()) await temp.delete();
      } on Object catch (_) {
        // O temporário órfão não atrapalha a próxima gravação.
      }
      return Err(e, st);
    }
  }

  /// Renomeia o arquivo atual para guardá-lo à parte, substituindo uma
  /// cópia anterior.
  Future<void> _moveAside() async {
    try {
      if (_file.existsSync()) await _file.rename(_unreadable.path);
    } on Object catch (e, st) {
      _log('não foi possível guardar o arquivo ilegível', e, st);
    }
  }

  Future<R> _enqueue<R>(Future<R> Function() operation) {
    final result = _tail.then((_) => operation());
    _tail = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  static void _log(String message, Object error, StackTrace st) =>
      developer.log(message, name: 'sudoku.data', error: error, stackTrace: st);
}
