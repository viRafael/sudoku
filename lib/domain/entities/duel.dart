import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel_code.dart';
import 'package:sudoku/domain/services/boot_clock.dart';

/// Quem fez o tabuleiro e quem o recebeu.
enum DuelRole { host, guest }

enum DuelState {
  /// Ainda não jogado neste aparelho.
  ready,
  playing,

  /// Terminado neste aparelho, com ou sem o resultado da outra pessoa.
  done,
}

/// Fim do duelo, visto deste aparelho.
enum DuelOutcome { won, lost, draw, nobodyFinished }

/// Vitórias em revanches seguidas com a mesma pessoa. Só o valor atual existe:
/// ele passa de um duelo para a revanche, e nenhum histórico é guardado.
typedef DuelScore = ({int mine, int theirs});

/// Contagem do tempo de um duelo.
///
/// Enquanto o aparelho não reinicia, o tempo é a diferença entre duas leituras
/// do relógio desde a inicialização: fechar o app ou acertar a hora não muda
/// nada. Depois de reiniciar, esse relógio recomeça; o tempo então continua do
/// último valor guardado, mais o que a hora do celular andou desde lá.
@immutable
final class DuelTimer {
  const new({
    required this.startBoot,
    required this.bootCount,
    required this.seenWall,
    this.seen = Duration.zero,
    this.approximate = false,
  });

  /// Começa a contar [countdown] depois de [now].
  factory startAfter(Duration countdown, BootReading now) => DuelTimer(
    startBoot: now.boot + countdown,
    bootCount: now.bootCount,
    seenWall: now.wall.add(countdown),
  );

  /// Valor do relógio do aparelho no início do duelo. Negativo quando ele
  /// começou antes do último reinício.
  final Duration startBoot;
  final int bootCount;

  /// Último tempo guardado, e a hora do celular naquele momento.
  final Duration seen;
  final DateTime seenWall;

  /// O aparelho reiniciou no meio, e parte do tempo veio da hora do celular.
  final bool approximate;

  /// O aparelho reiniciou desde a última leitura.
  bool rebooted(BootReading now) =>
      now.bootCount != bootCount ||
      // O relógio só anda para trás se recomeçou.
      now.boot + countdownSlack < startBoot + seen;

  /// Durante a contagem regressiva, a leitura é anterior ao início.
  static const countdownSlack = Duration(seconds: 5);

  /// Tempo de duelo em [now]. Negativo durante a contagem regressiva.
  Duration elapsed(BootReading now) {
    if (!rebooted(now)) return now.boot - startBoot;
    final away = now.wall.difference(seenWall);
    // Uma hora atrasada não devolve tempo.
    return seen + (away.isNegative ? Duration.zero : away);
  }

  /// Guarda o tempo de [now]. Depois de um reinício, passa a contar pelo
  /// relógio novo.
  DuelTimer mark(BootReading now) {
    final time = elapsed(now);
    return DuelTimer(
      startBoot: now.boot - time,
      bootCount: now.bootCount,
      seen: time.isNegative ? Duration.zero : time,
      seenWall: time.isNegative ? seenWall : now.wall,
      approximate: approximate || rebooted(now),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DuelTimer &&
      other.startBoot == startBoot &&
      other.bootCount == bootCount &&
      other.seen == seen &&
      other.seenWall == seenWall &&
      other.approximate == approximate;

  @override
  int get hashCode =>
      Object.hash(startBoot, bootCount, seen, seenWall, approximate);
}

/// Um duelo neste aparelho.
@immutable
final class Duel {
  new({
    required this.id,
    required this.role,
    required this.level,
    required List<int> givens,
    this.timer,
    this.mine,
    this.theirs,
    this.previous,
    this.score = (mine: 0, theirs: 0),
    this.counted = false,
    this.hidden = false,
    this.unseen = false,
  }) : givens = List<int>.unmodifiable(givens);

  /// Quanto tempo depois do início o duelo se encerra sozinho.
  static const limit = Duration(hours: 24);

  /// Da confirmação ao início do tempo.
  static const countdown = Duration(seconds: 3);

  final String id;
  final DuelRole role;
  final Difficulty level;
  final List<int> givens;

  /// Existe enquanto o duelo está sendo jogado.
  final DuelTimer? timer;
  final DuelResult? mine;

  /// Resultado da outra pessoa. Vale o primeiro que chegar.
  final DuelResult? theirs;

  /// Duelo de que este é a revanche.
  final String? previous;

  /// Placar antes deste duelo.
  final DuelScore score;

  /// A vitória ou a derrota já está nas estatísticas.
  final bool counted;

  /// A pessoa tirou o duelo da lista. O registro fica, para o mesmo convite não
  /// valer como novo.
  final bool hidden;

  /// Encerrou pelo prazo, e a pessoa ainda não abriu o resultado.
  final bool unseen;

  DuelState get state => mine != null
      ? DuelState.done
      : timer != null
      ? DuelState.playing
      : DuelState.ready;

  /// Alguém já jogou, ou está jogando, até onde este aparelho sabe.
  bool get started => state != DuelState.ready || theirs != null;

  bool get isHost => role == DuelRole.host;

  /// `null` enquanto falta o resultado de alguém.
  DuelOutcome? get outcome {
    final (me, other) = (mine, theirs);
    if (me == null || other == null) return null;
    if (me.gaveUp && other.gaveUp) return DuelOutcome.nobodyFinished;
    if (me.gaveUp) return DuelOutcome.lost;
    if (other.gaveUp) return DuelOutcome.won;
    return switch (me.time.inSeconds.compareTo(other.time.inSeconds)) {
      < 0 => DuelOutcome.won,
      > 0 => DuelOutcome.lost,
      _ => DuelOutcome.draw,
    };
  }

  /// Placar com o resultado deste duelo somado.
  DuelScore get scoreAfter => (
    mine: score.mine + (outcome == DuelOutcome.won ? 1 : 0),
    theirs: score.theirs + (outcome == DuelOutcome.lost ? 1 : 0),
  );

  /// Vitória ou derrota para as estatísticas, ou `null` se não há nenhuma.
  /// Desistir é derrota, mesmo sem saber da outra pessoa.
  bool? get wonForStats => switch (outcome) {
    DuelOutcome.won => true,
    DuelOutcome.lost || DuelOutcome.nobodyFinished => false,
    DuelOutcome.draw => null,
    null => (mine?.gaveUp ?? false) ? false : null,
  };

  /// O resultado deste aparelho, para a outra pessoa.
  DuelReport? get report => switch (mine) {
    final result? => DuelReport(id, fromHost: isHost, result: result),
    null => null,
  };

  Duel copyWith({
    DuelTimer? Function()? timer,
    DuelResult? mine,
    DuelResult? theirs,
    bool? counted,
    bool? hidden,
    bool? unseen,
  }) => Duel(
    id: id,
    role: role,
    level: level,
    givens: givens,
    timer: timer != null ? timer() : this.timer,
    mine: mine ?? this.mine,
    theirs: theirs ?? this.theirs,
    previous: previous,
    score: score,
    counted: counted ?? this.counted,
    hidden: hidden ?? this.hidden,
    unseen: unseen ?? this.unseen,
  );

  /// Encerra o duelo neste aparelho com o tempo de [now]. Passado o prazo, é
  /// desistência, mesmo com o tabuleiro completo.
  Duel finish(BootReading now, {required int mistakes, required bool gaveUp}) {
    final running = timer;
    if (running == null || mine != null) return this;
    final time = running.elapsed(now);
    final late = time >= limit;
    return copyWith(
      timer: () => null,
      mine: DuelResult(
        time: Duration(
          seconds: (late ? limit : time).inSeconds.clamp(0, limit.inSeconds),
        ),
        mistakes: mistakes,
        gaveUp: gaveUp || late,
        approximate: running.mark(now).approximate,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Duel &&
      other.id == id &&
      other.role == role &&
      other.level == level &&
      other.givens.join() == givens.join() &&
      other.timer == timer &&
      other.mine == mine &&
      other.theirs == theirs &&
      other.previous == previous &&
      other.score == score &&
      other.counted == counted &&
      other.hidden == hidden &&
      other.unseen == unseen;

  @override
  int get hashCode => Object.hash(
    id,
    role,
    level,
    givens.join(),
    timer,
    mine,
    theirs,
    previous,
    score,
    counted,
    hidden,
    unseen,
  );
}

/// Os duelos deste aparelho, do mais antigo ao mais novo.
@immutable
final class DuelBook {
  new({
    List<Duel> duels = const [],
    Set<String> used = const {},
    this.restarted = false,
  }) : duels = List.unmodifiable(duels),
       used = Set.unmodifiable(used);

  /// Quantos duelos ficam guardados.
  static const recentLimit = 50;

  final List<Duel> duels;

  /// Identificadores de todos os duelos já começados. Nunca são apagados: o
  /// mesmo convite não abre uma segunda tentativa.
  final Set<String> used;

  /// O arquivo anterior estava ilegível, e a pessoa ainda não foi avisada.
  final bool restarted;

  Duel? operator [](String id) =>
      duels.where((duel) => duel.id == id).firstOrNull;

  /// O duelo em andamento. Só pode haver um.
  Duel? get playing =>
      duels.where((d) => d.state == DuelState.playing).firstOrNull;

  /// A revanche do duelo [id] que ainda vale, se houver.
  Duel? rematchOf(String id) =>
      duels.where((d) => d.previous == id && !d.hidden).lastOrNull;

  /// Troca o duelo de mesmo identificador, ou o põe no fim. Os mais antigos
  /// além de [recentLimit] saem, menos o que está em andamento.
  DuelBook put(Duel duel) {
    final next = [
      for (final d in duels)
        if (d.id == duel.id) duel else d,
      if (this[duel.id] == null) duel,
    ];
    var extra = next.length - recentLimit;
    next.removeWhere(
      (d) => extra > 0 && d.state != DuelState.playing && extra-- > 0,
    );
    return DuelBook(
      duels: next,
      used: duel.state == DuelState.ready ? used : {...used, duel.id},
      restarted: restarted,
    );
  }

  /// Encerra como desistência o duelo cujo prazo acabou, com os [mistakes] que
  /// ele já tinha. Se o aparelho reiniciou, refaz a conta do tempo pelo relógio
  /// novo.
  DuelBook advance(BootReading now, {int mistakes = 0}) {
    final duel = playing;
    final timer = duel?.timer;
    if (duel == null || timer == null) return this;
    if (timer.elapsed(now) >= Duel.limit) {
      return put(
        duel
            .finish(now, mistakes: mistakes, gaveUp: true)
            .copyWith(unseen: true),
      );
    }
    return timer.rebooted(now)
        ? put(duel.copyWith(timer: () => timer.mark(now)))
        : this;
  }

  /// A pessoa já viu o aviso de [restarted].
  DuelBook acknowledged() =>
      restarted ? DuelBook(duels: duels, used: used) : this;

  @override
  bool operator ==(Object other) =>
      other is DuelBook &&
      other.restarted == restarted &&
      other.used.length == used.length &&
      other.used.containsAll(used) &&
      other.duels.length == duels.length &&
      Iterable<int>.generate(duels.length)
          .every((i) => other.duels[i] == duels[i]);

  @override
  int get hashCode => Object.hash(
    restarted,
    Object.hashAllUnordered(used),
    Object.hashAll(duels),
  );
}
