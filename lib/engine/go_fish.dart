import 'card_rng.dart';

/// Standard 52-card Go Fish. Books of four. No Flutter.
/// Official deal: 7 cards each for 2 players, 5 each for 3–6.
const fishMinSeats = 2;
const fishMaxSeats = 6;
const fishRankMarks = [
  'A',
  '2',
  '3',
  '4',
  '5',
  '6',
  '7',
  '8',
  '9',
  'T',
  'J',
  'Q',
  'K',
];
const fishSuitMarks = ['♣', '♦', '♥', '♠'];
const fishSuitLetters = ['C', 'D', 'H', 'S'];

/// Kids deck. Rank 1–13 is the animal id. Four copies share a rank.
/// Card codes stay the old letters so saved ponds still load.
class FishAnimal {
  const FishAnimal(this.one, this.many, this.tint);

  final String one;
  final String many;

  /// Storybook wash behind the animal. Not a suit.
  final int tint;
}

const fishAnimals = <FishAnimal>[
  FishAnimal('Fish', 'Fish', 0xFF7EB6D6),
  FishAnimal('Fox', 'Foxes', 0xFFE08A45),
  FishAnimal('Owl', 'Owls', 0xFFC4A574),
  FishAnimal('Bear', 'Bears', 0xFFC4894A),
  FishAnimal('Frog', 'Frogs', 0xFF7DA86A),
  FishAnimal('Cat', 'Cats', 0xFFE6D3B0),
  FishAnimal('Dog', 'Dogs', 0xFFD2A679),
  FishAnimal('Bunny', 'Bunnies', 0xFFE7C1C8),
  FishAnimal('Duck', 'Ducks', 0xFFE6C85A),
  FishAnimal('Turtle', 'Turtles', 0xFF8FBF8A),
  FishAnimal('Lion', 'Lions', 0xFFE2B15A),
  FishAnimal('Elephant', 'Elephants', 0xFFB7C4CE),
  FishAnimal('Pig', 'Pigs', 0xFFE7B4B0),
];

FishAnimal fishAnimal(int rank) =>
    fishAnimals[(rank - 1).clamp(0, fishAnimals.length - 1)];

class FishCard {
  const FishCard(this.rank, this.suit);

  /// 1 = ace … 13 = king.
  final int rank;

  /// 0 = clubs, 1 = diamonds, 2 = hearts, 3 = spades.
  final int suit;

  String get rankMark => fishRankMarks[rank - 1];
  String get suitMark => fishSuitMarks[suit];
  String get code => '$rankMark${fishSuitLetters[suit]}';

  static FishCard parse(String code) {
    final mark = code.substring(0, code.length - 1);
    final suitLetter = code.substring(code.length - 1);
    final rank = fishRankMarks.indexOf(mark) + 1;
    final suit = fishSuitLetters.indexOf(suitLetter);
    if (rank < 1 || suit < 0) {
      throw FormatException('bad fish card $code');
    }
    return FishCard(rank, suit);
  }

  @override
  bool operator ==(Object other) =>
      other is FishCard && other.rank == rank && other.suit == suit;

  @override
  int get hashCode => Object.hash(rank, suit);

  @override
  String toString() => code;
}

enum FishPhase { asking, handingOff, gameOver }

class FishSeat {
  FishSeat({
    required this.name,
    required this.isHuman,
    List<FishCard>? hand,
    List<int>? books,
  }) : hand = List<FishCard>.of(hand ?? const []),
       books = List<int>.of(books ?? const []);

  String name;
  bool isHuman;
  final List<FishCard> hand;
  final List<int> books;

  int get bookCount => books.length;

  Map<String, dynamic> toJson() => {
    'name': name,
    'human': isHuman,
    'hand': hand.map((c) => c.code).toList(),
    'books': List<int>.of(books),
  };

  factory FishSeat.fromJson(Map<String, dynamic> json) {
    return FishSeat(
      name: json['name'] as String,
      isHuman: json['human'] as bool? ?? true,
      hand: [
        for (final code in json['hand'] as List? ?? const [])
          FishCard.parse(code as String),
      ],
      books: [
        for (final rank in json['books'] as List? ?? const []) rank as int,
      ],
    );
  }
}

class FishAsk {
  const FishAsk({
    required this.from,
    required this.to,
    required this.rank,
    required this.hit,
    this.drawn,
  });

  final int from;
  final int to;
  final int rank;
  final bool hit;
  final FishCard? drawn;
}

class FishMatch {
  FishMatch._({
    required this.seats,
    required this.stock,
    required this.actor,
    required this.phase,
    this.lastNote = '',
    this.pendingHandTo,
    this.lastAsk,
    List<int>? winners,
    this.asks = 0,
  }) : winners = List<int>.of(winners ?? const []);

  final List<FishSeat> seats;
  final List<FishCard> stock;
  int actor;
  FishPhase phase;
  String lastNote;
  int? pendingHandTo;
  FishAsk? lastAsk;
  final List<int> winners;
  int asks;

  int get seatCount => seats.length;
  bool get unlocked => asks > 0;
  bool get over => phase == FishPhase.gameOver;
  bool get handingOff => phase == FishPhase.handingOff;
  FishSeat get actorSeat => seats[actor];
  int get pondCount => stock.length;
  int get booksOut => seats.fold(0, (n, s) => n + s.bookCount);

  static List<FishCard> freshDeck() {
    return [
      for (var rank = 1; rank <= 13; rank++)
        for (var suit = 0; suit < 4; suit++) FishCard(rank, suit),
    ];
  }

  static int dealCountFor(int seats) => seats <= 2 ? 7 : 5;

  factory FishMatch.newGame({
    required List<String> names,
    List<bool>? humans,
    CardRng? rng,
  }) {
    if (names.length < fishMinSeats || names.length > fishMaxSeats) {
      throw ArgumentError('Go Fish is $fishMinSeats–$fishMaxSeats seats');
    }
    final deck = freshDeck();
    _shuffleWith(deck, rng ?? RandomCardRng());
    final dealN = dealCountFor(names.length);
    final seats = <FishSeat>[];
    var i = 0;
    for (var s = 0; s < names.length; s++) {
      seats.add(
        FishSeat(
          name: names[s],
          isHuman: humans == null ? true : humans[s],
          hand: deck.sublist(i, i + dealN),
        ),
      );
      i += dealN;
    }
    final match = FishMatch._(
      seats: seats,
      stock: deck.sublist(i),
      actor: 0,
      phase: FishPhase.asking,
    );
    for (final seat in match.seats) {
      match._layBooks(seat);
    }
    match._refillIfEmpty(0);
    match.lastNote = 'Ask someone for a rank you hold.';
    return match;
  }

  /// Scripted table for tests. Does not shuffle.
  factory FishMatch.testDeal({
    required List<List<FishCard>> hands,
    List<FishCard> stock = const [],
    List<String>? names,
    List<bool>? humans,
    int actor = 0,
  }) {
    if (hands.length < fishMinSeats || hands.length > fishMaxSeats) {
      throw ArgumentError('Go Fish is $fishMinSeats–$fishMaxSeats seats');
    }
    final seats = <FishSeat>[
      for (var i = 0; i < hands.length; i++)
        FishSeat(
          name: names?[i] ?? 'Seat ${i + 1}',
          isHuman: humans?[i] ?? true,
          hand: hands[i],
        ),
    ];
    final match = FishMatch._(
      seats: seats,
      stock: List<FishCard>.of(stock),
      actor: actor,
      phase: FishPhase.asking,
    );
    for (final seat in match.seats) {
      match._layBooks(seat);
    }
    match._refillIfEmpty(actor);
    return match;
  }

  bool canAsk(int target, int rank) {
    if (phase != FishPhase.asking) return false;
    if (target == actor || target < 0 || target >= seats.length) return false;
    if (rank < 1 || rank > 13) return false;
    if (!actorSeat.hand.any((c) => c.rank == rank)) return false;
    if (seats[target].hand.isEmpty && stock.isEmpty) return false;
    return true;
  }

  List<int> ranksInHand(int seat) {
    final seen = <int>{};
    final out = <int>[];
    for (final card in seats[seat].hand) {
      if (seen.add(card.rank)) out.add(card.rank);
    }
    out.sort();
    return out;
  }

  /// Ask [target] for [rank]. Actor must hold that rank.
  void ask(int target, int rank) {
    if (!canAsk(target, rank)) {
      throw StateError('cannot ask');
    }
    asks += 1;
    final from = seats[actor];
    final to = seats[target];
    final taken = to.hand.where((c) => c.rank == rank).toList();
    if (taken.isNotEmpty) {
      to.hand.removeWhere((c) => c.rank == rank);
      from.hand.addAll(taken);
      lastAsk = FishAsk(from: actor, to: target, rank: rank, hit: true);
      lastNote =
          '${from.name} took ${taken.length} ${rankWord(rank, taken.length)} from ${to.name}. Ask again.';
      _layBooks(from);
      _refillIfEmpty(target);
      _refillIfEmpty(actor);
      if (_finishIfDone()) return;
      if (from.hand.isEmpty) _endTurn();
      return;
    }

    FishCard? drawn;
    if (stock.isNotEmpty) {
      drawn = stock.removeAt(0);
      from.hand.add(drawn);
    }
    final lucky = drawn != null && drawn.rank == rank;
    lastAsk = FishAsk(
      from: actor,
      to: target,
      rank: rank,
      hit: false,
      drawn: drawn,
    );
    if (drawn == null) {
      lastNote = '${to.name} had none. The pond is empty.';
    } else if (lucky) {
      lastNote =
          'Go Fish — ${from.name} drew a ${fishAnimal(drawn.rank).one}. Ask again.';
    } else {
      lastNote = 'Go Fish. ${from.name} drew from the pond.';
    }
    _layBooks(from);
    _refillIfEmpty(actor);
    if (_finishIfDone()) return;
    if (lucky && from.hand.isNotEmpty) return;
    _endTurn();
  }

  void handToNext() {
    if (phase != FishPhase.handingOff) {
      throw StateError('not handing off');
    }
    actor = pendingHandTo!;
    pendingHandTo = null;
    phase = FishPhase.asking;
    _refillIfEmpty(actor);
    if (_finishIfDone()) return;
    if (actorSeat.hand.isEmpty) {
      lastNote = '${actorSeat.name} has no cards. Passing.';
      _endTurn();
      return;
    }
    lastNote = '${actorSeat.name} — ask for a rank you hold.';
  }

  /// Most-held rank, then the fullest other hand. Cheap Lamp seat.
  ({int target, int rank})? lampAsk() {
    if (phase != FishPhase.asking) return null;
    final ranks = ranksInHand(actor);
    if (ranks.isEmpty) return null;
    ranks.sort((a, b) {
      final ca = actorSeat.hand.where((c) => c.rank == a).length;
      final cb = actorSeat.hand.where((c) => c.rank == b).length;
      return cb.compareTo(ca);
    });
    final rank = ranks.first;
    var best = -1;
    var bestN = -1;
    for (var i = 0; i < seats.length; i++) {
      if (i == actor) continue;
      if (seats[i].hand.length > bestN) {
        bestN = seats[i].hand.length;
        best = i;
      }
    }
    if (best < 0) return null;
    return (target: best, rank: rank);
  }

  void _endTurn() {
    if (over) return;
    var next = (actor + 1) % seats.length;
    for (var n = 0; n < seats.length; n++) {
      final seat = seats[next];
      if (seat.hand.isNotEmpty || stock.isNotEmpty) break;
      next = (next + 1) % seats.length;
    }
    if (next == actor && actorSeat.hand.isEmpty && stock.isEmpty) {
      _finishIfDone();
      return;
    }
    pendingHandTo = next;
    phase = FishPhase.handingOff;
  }

  void _layBooks(FishSeat seat) {
    for (var rank = 1; rank <= 13; rank++) {
      if (seat.books.contains(rank)) continue;
      final n = seat.hand.where((c) => c.rank == rank).length;
      if (n == 4) {
        seat.hand.removeWhere((c) => c.rank == rank);
        seat.books.add(rank);
        lastNote = '${seat.name} laid a book of ${rankWord(rank, 4)}.';
      }
    }
  }

  void _refillIfEmpty(int seatIndex) {
    final seat = seats[seatIndex];
    if (seat.hand.isNotEmpty || stock.isEmpty) return;
    seat.hand.add(stock.removeAt(0));
    _layBooks(seat);
  }

  static void _shuffleWith(List<FishCard> cards, CardRng rng) {
    for (var i = cards.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = cards[i];
      cards[i] = cards[j];
      cards[j] = tmp;
    }
  }

  bool _finishIfDone() {
    final cardsLeft =
        seats.fold<int>(0, (n, s) => n + s.hand.length) + stock.length;
    if (booksOut < 13 && cardsLeft > 0) return false;
    phase = FishPhase.gameOver;
    pendingHandTo = null;
    var best = 0;
    for (final seat in seats) {
      if (seat.bookCount > best) best = seat.bookCount;
    }
    winners
      ..clear()
      ..addAll([
        for (var i = 0; i < seats.length; i++)
          if (seats[i].bookCount == best) i,
      ]);
    if (winners.length == 1) {
      lastNote = '${seats[winners.first].name} took the pond.';
    } else {
      lastNote = 'The pond is split.';
    }
    return true;
  }

  Map<String, dynamic> toJson() => {
    'seats': [for (final s in seats) s.toJson()],
    'stock': [for (final c in stock) c.code],
    'actor': actor,
    'phase': phase.name,
    'note': lastNote,
    'pendingHandTo': pendingHandTo,
    'winners': List<int>.of(winners),
    'asks': asks,
    if (lastAsk != null)
      'lastAsk': {
        'from': lastAsk!.from,
        'to': lastAsk!.to,
        'rank': lastAsk!.rank,
        'hit': lastAsk!.hit,
        'drawn': lastAsk!.drawn?.code,
      },
  };

  factory FishMatch.fromJson(Map<String, dynamic> json) {
    final askJson = json['lastAsk'] as Map<String, dynamic>?;
    return FishMatch._(
      seats: [
        for (final raw in json['seats'] as List)
          FishSeat.fromJson(Map<String, dynamic>.from(raw as Map)),
      ],
      stock: [
        for (final code in json['stock'] as List? ?? const [])
          FishCard.parse(code as String),
      ],
      actor: json['actor'] as int? ?? 0,
      phase: FishPhase.values.byName(json['phase'] as String? ?? 'asking'),
      lastNote: json['note'] as String? ?? '',
      pendingHandTo: json['pendingHandTo'] as int?,
      winners: [for (final w in json['winners'] as List? ?? const []) w as int],
      asks: json['asks'] as int? ?? 0,
      lastAsk: askJson == null
          ? null
          : FishAsk(
              from: askJson['from'] as int,
              to: askJson['to'] as int,
              rank: askJson['rank'] as int,
              hit: askJson['hit'] as bool? ?? false,
              drawn: askJson['drawn'] == null
                  ? null
                  : FishCard.parse(askJson['drawn'] as String),
            ),
    );
  }
}

String rankWord(int rank, int n) {
  final animal = fishAnimal(rank);
  if (n == 1) return animal.one;
  return animal.many;
}

List<String> fishSeatNames(int count) {
  const names = ['You', 'Alex', 'Sam', 'Riley', 'Jordan', 'Casey'];
  if (count < fishMinSeats || count > fishMaxSeats) {
    throw ArgumentError('Go Fish is $fishMinSeats–$fishMaxSeats seats');
  }
  return names.take(count).toList();
}
