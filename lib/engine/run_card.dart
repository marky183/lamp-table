/// One playing card. Jacks are never pictured on the Run board.
enum RunSuit { clubs, diamonds, hearts, spades }

enum RunRank {
  ace,
  two,
  three,
  four,
  five,
  six,
  seven,
  eight,
  nine,
  ten,
  jack,
  queen,
  king,
}

class RunCard {
  const RunCard(this.suit, this.rank);

  final RunSuit suit;
  final RunRank rank;

  bool get isJack => rank == RunRank.jack;

  /// JS and JH — lift one unlocked opponent chip.
  bool get isOneEyed =>
      isJack && (suit == RunSuit.spades || suit == RunSuit.hearts);

  /// JC and JD — place on any open square.
  bool get isTwoEyed =>
      isJack && (suit == RunSuit.clubs || suit == RunSuit.diamonds);

  String get rankCode => switch (rank) {
    RunRank.ace => 'A',
    RunRank.two => '2',
    RunRank.three => '3',
    RunRank.four => '4',
    RunRank.five => '5',
    RunRank.six => '6',
    RunRank.seven => '7',
    RunRank.eight => '8',
    RunRank.nine => '9',
    RunRank.ten => 'T',
    RunRank.jack => 'J',
    RunRank.queen => 'Q',
    RunRank.king => 'K',
  };

  String get suitCode => switch (suit) {
    RunSuit.clubs => 'C',
    RunSuit.diamonds => 'D',
    RunSuit.hearts => 'H',
    RunSuit.spades => 'S',
  };

  String get code => '$rankCode$suitCode';

  String get rankLabel => rank == RunRank.ten ? '10' : rankCode;

  String get suitGlyph => switch (suit) {
    RunSuit.clubs => '♣',
    RunSuit.diamonds => '♦',
    RunSuit.hearts => '♥',
    RunSuit.spades => '♠',
  };

  bool get isRed => suit == RunSuit.hearts || suit == RunSuit.diamonds;

  /// Readable face for the rail and the board — never a trade name.
  String get face => '$rankLabel$suitGlyph';

  static RunCard parse(String raw) {
    final code = raw.trim().toUpperCase();
    if (code.length < 2) {
      throw FormatException('card $raw');
    }
    final suit = switch (code[code.length - 1]) {
      'C' => RunSuit.clubs,
      'D' => RunSuit.diamonds,
      'H' => RunSuit.hearts,
      'S' => RunSuit.spades,
      _ => throw FormatException('suit $raw'),
    };
    final rankRaw = code.substring(0, code.length - 1);
    final rank = switch (rankRaw) {
      'A' => RunRank.ace,
      '2' => RunRank.two,
      '3' => RunRank.three,
      '4' => RunRank.four,
      '5' => RunRank.five,
      '6' => RunRank.six,
      '7' => RunRank.seven,
      '8' => RunRank.eight,
      '9' => RunRank.nine,
      'T' || '10' => RunRank.ten,
      'J' => RunRank.jack,
      'Q' => RunRank.queen,
      'K' => RunRank.king,
      _ => throw FormatException('rank $raw'),
    };
    return RunCard(suit, rank);
  }

  /// Two 52-card decks, jacks included. 104 cards.
  static List<RunCard> twoDecks() {
    final out = <RunCard>[];
    for (var d = 0; d < 2; d++) {
      for (final suit in RunSuit.values) {
        for (final rank in RunRank.values) {
          out.add(RunCard(suit, rank));
        }
      }
    }
    return out;
  }

  static const boardRanks = <RunRank>[
    RunRank.ace,
    RunRank.two,
    RunRank.three,
    RunRank.four,
    RunRank.five,
    RunRank.six,
    RunRank.seven,
    RunRank.eight,
    RunRank.nine,
    RunRank.ten,
    RunRank.queen,
    RunRank.king,
  ];

  @override
  bool operator ==(Object other) =>
      other is RunCard && other.suit == suit && other.rank == rank;

  @override
  int get hashCode => Object.hash(suit, rank);

  @override
  String toString() => code;
}

class BoardCoord {
  const BoardCoord(this.row, this.col);

  final int row;
  final int col;

  int get index => row * 10 + col;

  bool get inBounds => row >= 0 && row < 10 && col >= 0 && col < 10;

  BoardCoord operator +(BoardCoord d) => BoardCoord(row + d.row, col + d.col);

  @override
  bool operator ==(Object other) =>
      other is BoardCoord && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => '($row,$col)';

  Map<String, int> toJson() => {'r': row, 'c': col};

  factory BoardCoord.fromJson(Map<String, dynamic> json) {
    return BoardCoord((json['r'] as num).toInt(), (json['c'] as num).toInt());
  }
}
