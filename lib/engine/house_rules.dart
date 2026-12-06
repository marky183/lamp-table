/// House rules for a Farkle match. Pure Dart, no Flutter.
enum PlayMode {
  /// This phone vs the local Lamp AI.
  soloVsAi,

  /// 2–8 humans, one phone, handoff beat between seats.
  passAndPlay,

  /// Two humans, async turns on the same engine. Needs a live transport.
  friendAsync,
}

enum FarklePenalty {
  /// Lose the unbanked turn only.
  loseTurn,

  /// Lose the turn and 500 from the banked score.
  minus500,

  /// Lose the turn; every third consecutive Farkle costs 1,000 from the bank.
  thirdMinus1000,
}

/// How hard Lamp (or any AI seat) presses a turn.
enum AiTemper {
  /// Banks earlier. Safer family-night play.
  cozy,

  /// Balanced Official-ish.
  steady,

  /// Presses luck. Blocks and opens hard, still inside the rules.
  sharp,
}

extension AiTemperCopy on AiTemper {
  String get padLabel => switch (this) {
    AiTemper.cozy => 'Cozy',
    AiTemper.steady => 'Steady',
    AiTemper.sharp => 'Sharp',
  };

  String get padHint => switch (this) {
    AiTemper.cozy => 'Banks earlier. Safer family night.',
    AiTemper.steady => 'Official-ish. She takes the middle road.',
    AiTemper.sharp => 'Presses her luck. Blocks and opens hard.',
  };
}

class HouseRules {
  const HouseRules({
    required this.playTo,
    required this.onTheBoard,
    required this.threeOnes,
    required this.straightEnabled,
    required this.threePairsEnabled,
    required this.hotDiceEnabled,
    required this.farklePenalty,
    required this.mode,
    required this.humanCount,
    this.aiTemper = AiTemper.steady,
    this.aiSeats = const [],
    this.lastRoundAfterGoal = true,
    this.seatNames = const [],
    this.scorecardOnly = false,
    this.runTable = false,
    this.runShape = '',
    this.runLayout = '',
    this.runLayoutCodes = const [],
  });

  /// Points required to win: 5,000 / 10,000 / 20,000.
  final int playTo;

  /// Minimum turn score to get on the board. 0 means already on.
  final int onTheBoard;

  /// Three 1s score either 300 or 1,000.
  final int threeOnes;

  /// Straight 1–6 scores 1,500 when enabled.
  final bool straightEnabled;

  /// Three pairs score 1,500 when enabled.
  final bool threePairsEnabled;

  /// Scoring all six dice lets the player roll all six again.
  final bool hotDiceEnabled;

  final FarklePenalty farklePenalty;
  final PlayMode mode;

  /// Seat total on pass-and-play (2–8). Solo vs AI stores 1.
  final int humanCount;

  /// Lamp mood for every AI chair. Scoring presets keep this.
  final AiTemper aiTemper;

  /// Extra Lamp chairs by index. Seat 0 (You) is never AI.
  /// Empty + [PlayMode.soloVsAi] means chair 1 is Lamp.
  final List<int> aiSeats;

  /// Official: first bank to [playTo] starts a last lap — every other seat
  /// gets one more turn, then the highest pad wins.
  final bool lastRoundAfterGoal;

  /// Optional names for human chairs. Empty entries keep the default labels.
  final List<String> seatNames;

  /// Physical-dice night: names and a scorecard, no pour on this phone.
  final bool scorecardOnly;

  /// Chips-on-the-board night. Exclusive with [scorecardOnly].
  final bool runTable;

  /// Run seating id: `solo`, `pairs`, `fours` (two sides: 3v3 or 4v4).
  /// Empty means the Official default for the chair count.
  final String runShape;

  /// Run picture id: `official`, `shuffle`, `mirror`, `rotate`, `lantern`,
  /// `custom`. Empty means Official.
  final String runLayout;

  /// Saved custom 10×10 codes when [runLayout] is `custom`.
  final List<String?> runLayoutCodes;

  static const minPassSeats = 2;
  static const maxPassSeats = 8;

  /// Chair names for pass-and-play. Index 0 is the local seat.
  static const passSeatNames = [
    'You',
    'Alex',
    'Sam',
    'Jordan',
    'Riley',
    'Casey',
    'Quinn',
    'Morgan',
  ];

  static const playToOptions = [5000, 10000, 20000];
  static const onTheBoardOptions = [0, 350, 500, 1000];
  static const threeOnesOptions = [300, 1000];
  static const straightScore = 1500;
  static const threePairsScore = 1500;
  static const twoTriplesScore = 2500;

  static const official = HouseRules(
    playTo: 10000,
    onTheBoard: 500,
    threeOnes: 1000,
    straightEnabled: true,
    threePairsEnabled: true,
    hotDiceEnabled: true,
    farklePenalty: FarklePenalty.loseTurn,
    mode: PlayMode.soloVsAi,
    humanCount: 1,
  );

  /// Our house default: Official race, already on the board (no 500 open).
  static const ourHouse = HouseRules(
    playTo: 10000,
    onTheBoard: 0,
    threeOnes: 1000,
    straightEnabled: true,
    threePairsEnabled: true,
    hotDiceEnabled: true,
    farklePenalty: FarklePenalty.loseTurn,
    mode: PlayMode.soloVsAi,
    humanCount: 1,
  );

  /// Kids: race to 5,000, no opening threshold, hot dice on.
  static const kids = HouseRules(
    playTo: 5000,
    onTheBoard: 0,
    threeOnes: 1000,
    straightEnabled: true,
    threePairsEnabled: true,
    hotDiceEnabled: true,
    farklePenalty: FarklePenalty.loseTurn,
    mode: PlayMode.soloVsAi,
    humanCount: 1,
  );

  int get seatCount => switch (mode) {
    PlayMode.soloVsAi => 2,
    PlayMode.passAndPlay => humanCount.clamp(minPassSeats, maxPassSeats),
    PlayMode.friendAsync => 2,
  };

  /// Lamp chairs on this pad. Friend-async has none.
  List<int> get resolvedAiSeats {
    if (mode == PlayMode.friendAsync) return const [];
    if (mode == PlayMode.soloVsAi && aiSeats.isEmpty) return const [1];
    final n = seatCount;
    final out = <int>{};
    for (final i in aiSeats) {
      if (i > 0 && i < n) out.add(i);
    }
    final list = out.toList()..sort();
    return list;
  }

  bool seatIsAi(int index) => resolvedAiSeats.contains(index);

  int get lampCount => resolvedAiSeats.length;

  int get tableHumans => seatCount - lampCount;

  bool get hasLamp => lampCount > 0;

  bool get isFillRestLamp =>
      lampCount > 0 && lampCount == seatCount - 1 && seatCount >= 2;

  bool get alreadyOnTheBoard => onTheBoard <= 0;

  /// Offline modes never need a network. Friend-async does.
  bool get requiresNetwork => mode == PlayMode.friendAsync;

  List<String> get playerNames {
    if (mode == PlayMode.friendAsync) return const ['You', 'Friend'];
    final n = seatCount;
    final ai = resolvedAiSeats.toSet();
    if (mode == PlayMode.soloVsAi ||
        (n == 2 && ai.length == 1 && ai.contains(1))) {
      return const ['You', 'Lamp'];
    }
    final names = passSeatNames.take(n).toList();
    final lamps = ai.length;
    var nLamp = 0;
    for (final i in ai) {
      nLamp++;
      names[i] = lamps == 1 ? 'Lamp' : 'Lamp $nLamp';
    }
    for (var i = 0; i < n && i < seatNames.length; i++) {
      final custom = seatNames[i].trim();
      if (custom.isEmpty || ai.contains(i)) continue;
      names[i] = custom;
    }
    return names;
  }

  /// Players knob / stand copy.
  String get playersKnobLabel {
    if (mode == PlayMode.friendAsync) return 'Friend · async';
    if (mode == PlayMode.soloVsAi ||
        (seatCount == 2 && lampCount == 1 && seatIsAi(1))) {
      return 'You + Lamp';
    }
    if (lampCount == 0) return '$seatCount · pass';
    if (isFillRestLamp) return '$seatCount · fill Lamp';
    return '$seatCount · $lampCount Lamp';
  }

  /// Shared mood for every Lamp chair.
  AiTemper temperForSeat(int index) => aiTemper;

  /// Pad copy for the Opening / on-the-board knob.
  static String openingKnobLabel(int n) {
    if (n <= 0) return '0 · already on';
    if (n == 500) return '500 · Official';
    if (n >= 1000 && n % 1000 == 0) return '${n ~/ 1000},000';
    return '$n';
  }

  HouseRules copyWith({
    int? playTo,
    int? onTheBoard,
    int? threeOnes,
    bool? straightEnabled,
    bool? threePairsEnabled,
    bool? hotDiceEnabled,
    FarklePenalty? farklePenalty,
    PlayMode? mode,
    int? humanCount,
    AiTemper? aiTemper,
    List<int>? aiSeats,
    bool? lastRoundAfterGoal,
    List<String>? seatNames,
    bool? scorecardOnly,
    bool? runTable,
    String? runShape,
    String? runLayout,
    List<String?>? runLayoutCodes,
  }) {
    return HouseRules(
      playTo: playTo ?? this.playTo,
      onTheBoard: onTheBoard ?? this.onTheBoard,
      threeOnes: threeOnes ?? this.threeOnes,
      straightEnabled: straightEnabled ?? this.straightEnabled,
      threePairsEnabled: threePairsEnabled ?? this.threePairsEnabled,
      hotDiceEnabled: hotDiceEnabled ?? this.hotDiceEnabled,
      farklePenalty: farklePenalty ?? this.farklePenalty,
      mode: mode ?? this.mode,
      humanCount: humanCount ?? this.humanCount,
      aiTemper: aiTemper ?? this.aiTemper,
      aiSeats: aiSeats ?? this.aiSeats,
      lastRoundAfterGoal: lastRoundAfterGoal ?? this.lastRoundAfterGoal,
      seatNames: seatNames ?? this.seatNames,
      scorecardOnly: scorecardOnly ?? this.scorecardOnly,
      runTable: runTable ?? this.runTable,
      runShape: runShape ?? this.runShape,
      runLayout: runLayout ?? this.runLayout,
      runLayoutCodes: runLayoutCodes ?? this.runLayoutCodes,
    );
  }

  HouseRules withAllHuman() {
    final n = seatCount.clamp(minPassSeats, maxPassSeats);
    return copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: n,
      aiSeats: const [],
    );
  }

  HouseRules withFillRestLamp() {
    final n = seatCount.clamp(minPassSeats, maxPassSeats);
    final lamps = [for (var i = 1; i < n; i++) i];
    if (n == 2) {
      return copyWith(
        mode: PlayMode.soloVsAi,
        humanCount: 1,
        aiSeats: const [1],
      );
    }
    return copyWith(mode: PlayMode.passAndPlay, humanCount: n, aiSeats: lamps);
  }

  HouseRules withSeatTotal(int n) {
    final seats = n.clamp(minPassSeats, maxPassSeats);
    final keep = [
      for (final i in resolvedAiSeats)
        if (i > 0 && i < seats) i,
    ];
    final names = [
      for (var i = 0; i < seats; i++) i < seatNames.length ? seatNames[i] : '',
    ];
    if (seats == 2 && keep.length == 1 && keep.single == 1) {
      return copyWith(
        mode: PlayMode.soloVsAi,
        humanCount: 1,
        aiSeats: const [1],
        seatNames: names,
      );
    }
    return copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: seats,
      aiSeats: keep,
      seatNames: names,
    );
  }

  HouseRules withSeatName(int index, String name) {
    final n = seatCount;
    if (index < 0 || index >= n) return this;
    final next = [
      for (var i = 0; i < n; i++) i < seatNames.length ? seatNames[i] : '',
    ];
    next[index] = name;
    return copyWith(seatNames: next);
  }

  /// Toggle a chair (not You). Friend-async ignores this.
  HouseRules toggleChairAi(int index) {
    if (mode == PlayMode.friendAsync) return this;
    if (index <= 0) return this;
    final n = seatCount;
    if (index >= n) return this;
    final next = resolvedAiSeats.toSet();
    if (next.contains(index)) {
      next.remove(index);
    } else {
      next.add(index);
    }
    final lamps = (next.toList()..sort());
    if (n == 2 && lamps.length == 1 && lamps.single == 1) {
      return copyWith(
        mode: PlayMode.soloVsAi,
        humanCount: 1,
        aiSeats: const [1],
      );
    }
    return copyWith(mode: PlayMode.passAndPlay, humanCount: n, aiSeats: lamps);
  }

  bool sameSeating(HouseRules other) {
    if (mode != other.mode || seatCount != other.seatCount) return false;
    final a = resolvedAiSeats;
    final b = other.resolvedAiSeats;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Scoring knobs only — seating stays as-is when applying a preset.
  HouseRules withScoringFrom(HouseRules other) {
    return copyWith(
      playTo: other.playTo,
      onTheBoard: other.onTheBoard,
      threeOnes: other.threeOnes,
      straightEnabled: other.straightEnabled,
      threePairsEnabled: other.threePairsEnabled,
      hotDiceEnabled: other.hotDiceEnabled,
      farklePenalty: other.farklePenalty,
      lastRoundAfterGoal: other.lastRoundAfterGoal,
    );
  }

  bool sameScoring(HouseRules other) {
    return playTo == other.playTo &&
        onTheBoard == other.onTheBoard &&
        threeOnes == other.threeOnes &&
        straightEnabled == other.straightEnabled &&
        threePairsEnabled == other.threePairsEnabled &&
        hotDiceEnabled == other.hotDiceEnabled &&
        farklePenalty == other.farklePenalty &&
        lastRoundAfterGoal == other.lastRoundAfterGoal;
  }

  Map<String, Object?> toJson() => {
    'playTo': playTo,
    'onTheBoard': onTheBoard,
    'threeOnes': threeOnes,
    'straightEnabled': straightEnabled,
    'threePairsEnabled': threePairsEnabled,
    'hotDiceEnabled': hotDiceEnabled,
    'farklePenalty': farklePenalty.name,
    'mode': mode.name,
    'humanCount': humanCount,
    'aiTemper': aiTemper.name,
    'aiSeats': aiSeats,
    'lastRoundAfterGoal': lastRoundAfterGoal,
    'seatNames': seatNames,
    'scorecardOnly': scorecardOnly,
    'runTable': runTable,
    'runShape': runShape,
    'runLayout': runLayout,
    'runLayoutCodes': runLayoutCodes,
  };

  factory HouseRules.fromJson(Map<String, dynamic> json) {
    return HouseRules(
      playTo: json['playTo'] as int,
      onTheBoard: json['onTheBoard'] as int,
      threeOnes: json['threeOnes'] as int,
      straightEnabled: json['straightEnabled'] as bool,
      threePairsEnabled: json['threePairsEnabled'] as bool,
      hotDiceEnabled: json['hotDiceEnabled'] as bool,
      farklePenalty: FarklePenalty.values.byName(
        json['farklePenalty'] as String,
      ),
      mode: PlayMode.values.byName(json['mode'] as String),
      humanCount: json['humanCount'] as int,
      aiTemper: parseAiTemper(json['aiTemper']),
      aiSeats: parseAiSeats(json['aiSeats']),
      lastRoundAfterGoal: json['lastRoundAfterGoal'] as bool? ?? true,
      seatNames: parseSeatNames(json['seatNames']),
      scorecardOnly: json['scorecardOnly'] as bool? ?? false,
      runTable: json['runTable'] as bool? ?? false,
      runShape: json['runShape'] as String? ?? '',
      runLayout: json['runLayout'] as String? ?? '',
      runLayoutCodes: parseLayoutCodes(json['runLayoutCodes']),
    );
  }

  /// Old pads without a key sit on Steady.
  static AiTemper parseAiTemper(Object? raw) {
    if (raw is String) {
      for (final t in AiTemper.values) {
        if (t.name == raw) return t;
      }
    }
    return AiTemper.steady;
  }

  /// Old pads without a key are all-human (or You + Lamp via [soloVsAi]).
  static List<int> parseAiSeats(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final e in raw)
        if (e is int) e else if (e is num) e.toInt(),
    ];
  }

  static List<String> parseSeatNames(Object? raw) {
    if (raw is! List) return const [];
    return [for (final e in raw) e.toString()];
  }

  static List<String?> parseLayoutCodes(Object? raw) {
    if (raw is! List) return const [];
    return [for (final e in raw) e == null ? null : e.toString()];
  }

  @override
  bool operator ==(Object other) {
    return other is HouseRules &&
        other.playTo == playTo &&
        other.onTheBoard == onTheBoard &&
        other.threeOnes == threeOnes &&
        other.straightEnabled == straightEnabled &&
        other.threePairsEnabled == threePairsEnabled &&
        other.hotDiceEnabled == hotDiceEnabled &&
        other.farklePenalty == farklePenalty &&
        other.mode == mode &&
        other.humanCount == humanCount &&
        other.aiTemper == aiTemper &&
        _listEq(other.aiSeats, aiSeats) &&
        other.lastRoundAfterGoal == lastRoundAfterGoal &&
        other.scorecardOnly == scorecardOnly &&
        other.runTable == runTable &&
        other.runShape == runShape &&
        other.runLayout == runLayout &&
        _nullableStringListEq(other.runLayoutCodes, runLayoutCodes) &&
        _stringListEq(other.seatNames, seatNames);
  }

  @override
  int get hashCode => Object.hash(
    playTo,
    onTheBoard,
    threeOnes,
    straightEnabled,
    threePairsEnabled,
    hotDiceEnabled,
    farklePenalty,
    mode,
    humanCount,
    aiTemper,
    Object.hashAll(aiSeats),
    lastRoundAfterGoal,
    scorecardOnly,
    runTable,
    runShape,
    runLayout,
    Object.hashAll(runLayoutCodes),
    Object.hashAll(seatNames),
  );
}

bool _listEq(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _stringListEq(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _nullableStringListEq(List<String?> a, List<String?> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

enum RulesPreset { official, ourHouse, kids, custom }

RulesPreset classifyPreset(HouseRules rules, HouseRules? ourHouse) {
  if (rules.sameScoring(HouseRules.official)) return RulesPreset.official;
  if (rules.sameScoring(HouseRules.kids)) return RulesPreset.kids;
  if (ourHouse != null && rules.sameScoring(ourHouse)) {
    return RulesPreset.ourHouse;
  }
  if (rules.sameScoring(HouseRules.ourHouse)) return RulesPreset.ourHouse;
  return RulesPreset.custom;
}

/// Run night pills: Official picture, Kids = Lantern, else Our house.
RulesPreset classifyRunPreset(HouseRules rules, HouseRules? ourHouse) {
  final layout = rules.runLayout;
  if (layout.isEmpty || layout == 'official') return RulesPreset.official;
  if (layout == 'lantern') return RulesPreset.kids;
  if (ourHouse != null && ourHouse.runLayout == layout) {
    return RulesPreset.ourHouse;
  }
  return RulesPreset.ourHouse;
}
