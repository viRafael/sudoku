import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/cell.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/variant.dart';

import 'fakes.dart';

/// Partida no meio, em que a dica usa a técnica do nome e chega ao número no
/// segundo passo.
GameSession _midGame(String givens, String now, String solution) {
  final fixed = parseGrid(givens);
  final values = parseGrid(now);
  return GameSession.start(
    difficulty: Difficulty.expert,
    givens: fixed,
    solution: parseGrid(solution),
  ).copyWith(
    board: Board([
      for (var i = 0; i < Variant.classic.cellCount; i++)
        if (fixed[i] != 0) Cell.given(fixed[i]) else Cell(value: values[i]),
    ]),
  );
}

/// O 2 do bloco 1 só cabe nas células 18 e 20; sai da 23, que fica com 6.
GameSession pointingGame() => _midGame(
  '000000002309000016010090780000000031040013600006700009700000000003100470'
      '020450060',
  '400501392309000516010390784000000031040013657136705049704030120003100470'
      '821457963',
  '468571392379248516215396784587964231942813657136725849754639128693182475'
      '821457963',
);

/// Cadeia 2, 20, 23, 77: o 2 sai da célula 5 e fica na 2.
GameSession xyChainGame() => _midGame(
  '390000000480000010050000200000020090200604000010305008000109540960040000'
      '007000860',
  '390400675480000913750900284530021096270604351610305028823169547965040132'
      '147000869',
  '392418675486572913751936284538721496279684351614395728823169547965847132'
      '147253869',
);

/// O 3 sai da célula 0 só por contradição, e fica na 10.
GameSession contradictionGame() => _midGame(
  '000100000900000250070205094003000006080004000041506000000460009000080600'
      '209000000',
  '025149060904678250076235094593807006682304000741506000008460009407980600'
      '269750000',
  '825149367934678251176235894593817426682394715741526983318462579457981632'
      '269753148',
);
