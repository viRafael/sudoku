/// Motor de Sudoku em Dart puro: gerador, solucionador e verificação de
/// unicidade. Não depende de Flutter.
library;

export 'src/generator.dart'
    show
        GenerationException,
        GenerationProfile,
        Generator,
        Puzzle,
        TechniqueRequirement;
export 'src/grid.dart' show cellCount, size;
export 'src/rater.dart' show Rater;
export 'src/solver.dart' show Solver;
export 'src/validator.dart' show Validator;
