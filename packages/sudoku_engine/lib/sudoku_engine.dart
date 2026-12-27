/// Motor de Sudoku em Dart puro: gerador, solucionador e verificação de
/// unicidade. Não depende de Flutter.
library;

export 'src/diagonal_stock.dart' show DiagonalStock;
export 'src/generator.dart'
    show GenerationException, GenerationProfile, Generator, Puzzle;
export 'src/grid.dart' show cellCount, size;
export 'src/rater.dart'
    show Candidate, LogicStep, NextStep, Rater, Rating, Technique;
export 'src/solver.dart' show Solver;
export 'src/stable_random.dart' show StableRandom;
export 'src/trainer.dart' show Trainer;
export 'src/validator.dart' show Validator;
export 'src/variant.dart' show Layout, Variant;
