import 'card_rng.dart';
import 'run_card.dart';

/// One square on the 10×10 Run board.
class RunSquare {
  const RunSquare({required this.at, this.card});

  final BoardCoord at;
  final RunCard? card;

  bool get isFree => card == null;
}

/// How the 10×10 picture is chosen. Arrangement is data — never a hard-coded
/// branch in play/remove. Friend-async later ships [RunBoard.codes] on the
/// table envelope so both chairs see the same picture.
enum RunLayout {
  /// Path 2 Official sheet. Default.
  official,

  /// Same 96 non-jacks, new places every deal. Corners stay free.
  shuffle,

  /// Official flipped left–right.
  mirror,

  /// Official turned 90° clockwise.
  rotate,

  /// Baked DIY alternate: suit bands, twins together. Kids night uses this.
  lantern,

  /// A picture the table kept. Codes travel on the pad.
  custom,
}

extension RunLayoutCopy on RunLayout {
  String get id => name;

  String get padLabel => switch (this) {
    RunLayout.official => 'Official picture',
    RunLayout.shuffle => 'Shuffle each deal',
    RunLayout.mirror => 'Mirror Official',
    RunLayout.rotate => 'Rotate Official',
    RunLayout.lantern => 'Lantern · pairs',
    RunLayout.custom => 'Saved picture',
  };

  String get padHint => switch (this) {
    RunLayout.official => 'The stock 10×10. Two of every card, free corners.',
    RunLayout.shuffle =>
      'Same cards, new places every deal. Corners stay free.',
    RunLayout.mirror => 'Official flipped left–right.',
    RunLayout.rotate => 'Official turned 90°.',
    RunLayout.lantern => 'Suits sit in bands, twins together. Easier to read.',
    RunLayout.custom => 'The picture you kept from a deal.',
  };

  static RunLayout parse(String? raw) {
    for (final layout in RunLayout.values) {
      if (layout.name == raw) return layout;
    }
    return RunLayout.official;
  }
}

/// A legal 10×10 picture. Path 2: free corners, two of every non-jack,
/// jacks never pictured.
class RunBoard {
  RunBoard(List<String?> codes, {this.layout = RunLayout.official})
    : codes = List<String?>.unmodifiable(codes),
      squares = _squaresFrom(codes);

  final List<String?> codes;
  final RunLayout layout;
  final List<RunSquare> squares;

  static const size = 10;

  static final official = RunBoard(
    OfficialBoard.codes,
    layout: RunLayout.official,
  );

  static final lantern = RunBoard(_lanternCodes(), layout: RunLayout.lantern);

  static final mirror = _mirrorOf(official, RunLayout.mirror);

  static final rotate = _rotate90(official, RunLayout.rotate);

  RunSquare at(int row, int col) => squares[row * size + col];

  RunSquare byIndex(int index) => squares[index];

  static bool isFree(int row, int col) =>
      (row == 0 || row == 9) && (col == 0 || col == 9);

  List<BoardCoord> squaresFor(RunCard card) {
    if (card.isJack) return const [];
    return [
      for (final square in squares)
        if (square.card == card) square.at,
    ];
  }

  bool get isLegal => codesAreLegal(codes);

  static bool codesAreLegal(List<String?> codes) {
    if (codes.length != 100) return false;
    final counts = <String, int>{};
    for (var i = 0; i < 100; i++) {
      final row = i ~/ size;
      final col = i % size;
      final code = codes[i];
      if (isFree(row, col)) {
        if (code != null) return false;
        continue;
      }
      if (code == null) return false;
      final RunCard card;
      try {
        card = RunCard.parse(code);
      } catch (_) {
        return false;
      }
      if (card.isJack) return false;
      counts[card.code] = (counts[card.code] ?? 0) + 1;
    }
    if (counts.length != 48) return false;
    for (final suit in RunSuit.values) {
      for (final rank in RunCard.boardRanks) {
        if (counts[RunCard(suit, rank).code] != 2) return false;
      }
    }
    return true;
  }

  static RunBoard fromLayout(
    RunLayout layout, {
    CardRng? rng,
    List<String?>? custom,
  }) {
    switch (layout) {
      case RunLayout.official:
        return official;
      case RunLayout.shuffle:
        return shuffle(rng ?? RandomCardRng());
      case RunLayout.mirror:
        return mirror;
      case RunLayout.rotate:
        return rotate;
      case RunLayout.lantern:
        return lantern;
      case RunLayout.custom:
        if (custom != null && codesAreLegal(custom)) {
          return RunBoard(custom, layout: RunLayout.custom);
        }
        return official;
    }
  }

  /// Rearrange the Official multiset. Corners stay free; two of each remain.
  static RunBoard shuffle(CardRng rng) {
    final pool = [
      for (final code in OfficialBoard.codes)
        if (code != null) code,
    ];
    for (var i = pool.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = pool[i];
      pool[i] = pool[j];
      pool[j] = tmp;
    }
    return RunBoard(_fillSkippingCorners(pool), layout: RunLayout.shuffle);
  }

  static RunBoard fromCodes(
    List<String?> codes, {
    RunLayout layout = RunLayout.custom,
  }) {
    if (!codesAreLegal(codes)) return official;
    return RunBoard(codes, layout: layout);
  }

  Map<String, Object?> toJson() => {'layout': layout.name, 'codes': codes};

  factory RunBoard.fromJson(Map<String, dynamic>? json) {
    if (json == null) return official;
    final layout = RunLayoutCopy.parse(json['layout'] as String?);
    final raw = json['codes'];
    if (raw is! List) {
      return fromLayout(layout);
    }
    final codes = <String?>[
      for (final e in raw) e == null ? null : e.toString(),
    ];
    if (layout == RunLayout.shuffle && codesAreLegal(codes)) {
      return RunBoard(codes, layout: RunLayout.shuffle);
    }
    return fromLayout(layout, custom: codes);
  }

  static List<RunSquare> _squaresFrom(List<String?> codes) {
    return [
      for (var i = 0; i < codes.length; i++)
        RunSquare(
          at: BoardCoord(i ~/ size, i % size),
          card: codes[i] == null ? null : RunCard.parse(codes[i]!),
        ),
    ];
  }

  static List<String?> _fillSkippingCorners(List<String> pool) {
    final out = List<String?>.filled(100, null);
    var k = 0;
    for (var i = 0; i < 100; i++) {
      if (isFree(i ~/ size, i % size)) continue;
      out[i] = pool[k++];
    }
    return out;
  }

  static List<String?> _lanternCodes() {
    final pool = <String>[];
    for (final suit in RunSuit.values) {
      for (final rank in RunCard.boardRanks) {
        final code = RunCard(suit, rank).code;
        pool.add(code);
        pool.add(code);
      }
    }
    return _fillSkippingCorners(pool);
  }

  static RunBoard _mirrorOf(RunBoard src, RunLayout layout) {
    final out = List<String?>.filled(100, null);
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        out[r * size + (size - 1 - c)] = src.codes[r * size + c];
      }
    }
    return RunBoard(out, layout: layout);
  }

  static RunBoard _rotate90(RunBoard src, RunLayout layout) {
    final out = List<String?>.filled(100, null);
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        out[c * size + (size - 1 - r)] = src.codes[r * size + c];
      }
    }
    return RunBoard(out, layout: layout);
  }
}

/// Official-constraint board as data. Engine never hard-codes a picture.
///
/// Path 2 defaults: four free corners; every non-jack card twice; jacks
/// never pictured. The outer ring follows the original commercial board
/// (2♠–9♠ across the top, clubs down the left, hearts along the bottom,
/// mixed spades/diamonds on the right). The interior is a complete
/// two-of-each arrangement so tests can lock the 2-copy rule.
class OfficialBoard {
  static const size = 10;

  /// 100 cells, row-major. Null = free corner.
  static const codes = <String?>[
    null,
    '2S',
    '3S',
    '4S',
    '5S',
    '6S',
    '7S',
    '8S',
    '9S',
    null,
    '6C',
    '2C',
    '3C',
    '4C',
    '5C',
    '2H',
    '3H',
    '4H',
    '5H',
    'TS',
    '7C',
    '6D',
    '7D',
    '8D',
    '9D',
    'TD',
    'QD',
    'KD',
    'AD',
    'QS',
    '8C',
    '2C',
    '3C',
    '4C',
    '5C',
    '2H',
    '3H',
    '4H',
    '5H',
    'KS',
    '9C',
    '6D',
    '7D',
    '8D',
    '9D',
    'TD',
    'QD',
    'KD',
    'AD',
    'AS',
    'TC',
    '2S',
    '3S',
    '4S',
    '5S',
    '6S',
    '7S',
    '8S',
    '9S',
    '2D',
    'QC',
    'TS',
    'QS',
    'KS',
    'AS',
    '6C',
    '7C',
    '8C',
    '9C',
    '3D',
    'KC',
    'TC',
    'QC',
    'KC',
    'AC',
    'AH',
    'KH',
    'QH',
    'TH',
    '4D',
    'AC',
    '9H',
    '8H',
    '7H',
    '6H',
    '2D',
    '3D',
    '4D',
    '5D',
    '5D',
    null,
    'AH',
    'KH',
    'QH',
    'TH',
    '9H',
    '8H',
    '7H',
    '6H',
    null,
  ];

  static final List<RunSquare> squares = [
    for (var i = 0; i < codes.length; i++)
      RunSquare(
        at: BoardCoord(i ~/ size, i % size),
        card: codes[i] == null ? null : RunCard.parse(codes[i]!),
      ),
  ];

  static RunSquare at(int row, int col) => squares[row * size + col];

  static RunSquare byIndex(int index) => squares[index];

  static bool isFree(int row, int col) => RunBoard.isFree(row, col);

  static List<BoardCoord> squaresFor(RunCard card) =>
      RunBoard.official.squaresFor(card);

  /// Every five-in-a-row window. Free corners sit inside some of these.
  static final List<List<BoardCoord>> fiveWindows = _buildFiveWindows();

  static List<List<BoardCoord>> _buildFiveWindows() {
    const dirs = [
      BoardCoord(0, 1),
      BoardCoord(1, 0),
      BoardCoord(1, 1),
      BoardCoord(1, -1),
    ];
    final out = <List<BoardCoord>>[];
    for (final d in dirs) {
      for (var r = 0; r < size; r++) {
        for (var c = 0; c < size; c++) {
          final cells = <BoardCoord>[];
          var ok = true;
          for (var i = 0; i < 5; i++) {
            final at = BoardCoord(r + d.row * i, c + d.col * i);
            if (!at.inBounds) {
              ok = false;
              break;
            }
            cells.add(at);
          }
          if (ok) out.add(cells);
        }
      }
    }
    return out;
  }
}
