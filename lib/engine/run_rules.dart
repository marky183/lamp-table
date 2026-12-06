import 'run_board.dart';

/// How seats map onto chip colors. One model — [seatTeams] is the data.
enum RunShape {
  /// Each chair is its own color. 1v1, and free-for-all at 3 / 5 / 7.
  solo,

  /// Teams of two, partners opposite (A B … A B …). 4 = 2v2, 6 = 3×2,
  /// 8 = 4×2.
  pairs,

  /// Two sides, seats alternate A B A B. 6 = 3v3, 8 = 4v4.
  /// Persist id stays `fours` (house 4v4); six-chair 3v3 uses the same model.
  fours,
}

extension RunShapeId on RunShape {
  String get id => name;

  String padLabel(int seats) => switch (this) {
    RunShape.solo when seats == 2 => '1v1',
    RunShape.solo => 'Free for all',
    RunShape.pairs when seats == 4 => '2v2 · opposite',
    RunShape.pairs when seats == 6 => '3×2 · opposite',
    RunShape.pairs when seats == 8 => '4×2 · opposite',
    RunShape.pairs => 'Pairs · opposite',
    RunShape.fours when seats == 6 => '3v3 · two sides',
    RunShape.fours => '4v4 · two sides',
  };

  static RunShape parse(String? raw) {
    for (final s in RunShape.values) {
      if (s.name == raw) return s;
    }
    return RunShape.solo;
  }
}

/// Official-ish Run seating. Team count is derived from [seatTeams].
class RunRules {
  const RunRules({
    required this.seatCount,
    required this.handSize,
    required this.runsToWin,
    required this.seatTeams,
    required this.shape,
    this.seatNames = const [],
    this.layout = RunLayout.official,
    this.layoutCodes = const [],
  });

  final int seatCount;
  final int handSize;
  final int runsToWin;

  /// Team id per seat. Length is [seatCount]. Partners share an id.
  final List<int> seatTeams;
  final RunShape shape;
  final List<String> seatNames;

  /// Picture on the felt. Travels with the table for a later friend-async.
  final RunLayout layout;

  /// Saved custom codes when [layout] is [RunLayout.custom].
  final List<String?> layoutCodes;

  int get teamCount => {for (final t in seatTeams) t}.length;

  bool get partners => teamCount < seatCount;

  int teamForSeat(int index) => seatTeams[index];

  List<int> seatsOnTeam(int teamId) => [
    for (var i = 0; i < seatTeams.length; i++)
      if (seatTeams[i] == teamId) i,
  ];

  static const minSeats = 2;
  static const maxSeats = 8;

  static const official2 = RunRules(
    seatCount: 2,
    handSize: 7,
    runsToWin: 2,
    seatTeams: [0, 1],
    shape: RunShape.solo,
  );

  static const official3 = RunRules(
    seatCount: 3,
    handSize: 6,
    runsToWin: 1,
    seatTeams: [0, 1, 2],
    shape: RunShape.solo,
  );

  static const official4 = RunRules(
    seatCount: 4,
    handSize: 6,
    runsToWin: 2,
    seatTeams: [0, 1, 0, 1],
    shape: RunShape.pairs,
  );

  /// 5 FFA: Official has no five-chair table. Hand is 5 (same as six chairs)
  /// so the deal curve stays 7 / 6 / 6 / 5 / 5 / 5 / 4.
  static const official5 = RunRules(
    seatCount: 5,
    handSize: 5,
    runsToWin: 1,
    seatTeams: [0, 1, 2, 3, 4],
    shape: RunShape.solo,
  );

  static const official6 = RunRules(
    seatCount: 6,
    handSize: 5,
    runsToWin: 2,
    seatTeams: [0, 1, 2, 0, 1, 2],
    shape: RunShape.pairs,
  );

  /// House option: six chairs, two sides of three. Same five-card deal.
  static const official6sides = RunRules(
    seatCount: 6,
    handSize: 5,
    runsToWin: 2,
    seatTeams: [0, 1, 0, 1, 0, 1],
    shape: RunShape.fours,
  );

  /// 7 FFA: no Official seven. Keep five cards like six chairs.
  static const official7 = RunRules(
    seatCount: 7,
    handSize: 5,
    runsToWin: 1,
    seatTeams: [0, 1, 2, 3, 4, 5, 6],
    shape: RunShape.solo,
  );

  /// Eight chairs, four pairs opposite. Official eight-hand is four cards.
  static const official8pairs = RunRules(
    seatCount: 8,
    handSize: 4,
    runsToWin: 2,
    seatTeams: [0, 1, 2, 3, 0, 1, 2, 3],
    shape: RunShape.pairs,
  );

  /// House option: eight chairs, two sides of four. Same four-card deal.
  static const official8fours = RunRules(
    seatCount: 8,
    handSize: 4,
    runsToWin: 2,
    seatTeams: [0, 1, 0, 1, 0, 1, 0, 1],
    shape: RunShape.fours,
  );

  static RunShape defaultShape(int seats) {
    return switch (seats) {
      4 || 6 || 8 => RunShape.pairs,
      _ => RunShape.solo,
    };
  }

  static bool shapeLegal(int seats, RunShape shape) {
    return switch (shape) {
      RunShape.solo => seats == 2 || seats == 3 || seats == 5 || seats == 7,
      RunShape.pairs => seats == 4 || seats == 6 || seats == 8,
      RunShape.fours => seats == 6 || seats == 8,
    };
  }

  static List<RunShape> shapesFor(int seats) {
    return [
      for (final s in RunShape.values)
        if (shapeLegal(seats, s)) s,
    ];
  }

  static List<int> teamsFor(int seats, RunShape shape) {
    return switch (shape) {
      RunShape.solo => [for (var i = 0; i < seats; i++) i],
      RunShape.pairs => [for (var i = 0; i < seats; i++) i % (seats ~/ 2)],
      RunShape.fours => [for (var i = 0; i < seats; i++) i % 2],
    };
  }

  static int handSizeFor(int seats) => switch (seats) {
    2 => 7,
    3 || 4 => 6,
    5 || 6 || 7 => 5,
    _ => 4,
  };

  /// 1v1 is solo but still needs two runs — Official two-chair table.
  static int runsFor(int seats, RunShape shape) {
    if (seats == 2) return 2;
    if (shape == RunShape.solo) return 1;
    return 2;
  }

  static RunRules forTable(
    int seats, {
    RunShape? shape,
    List<String> names = const [],
    RunLayout layout = RunLayout.official,
    List<String?> layoutCodes = const [],
  }) {
    final n = seats.clamp(minSeats, maxSeats);
    var resolved = shape ?? defaultShape(n);
    if (!shapeLegal(n, resolved)) resolved = defaultShape(n);
    return RunRules(
      seatCount: n,
      handSize: handSizeFor(n),
      runsToWin: runsFor(n, resolved),
      seatTeams: teamsFor(n, resolved),
      shape: resolved,
      seatNames: names,
      layout: layout,
      layoutCodes: layoutCodes,
    );
  }

  static RunRules officialFor(
    int seats, {
    List<String> names = const [],
    RunShape? shape,
  }) => forTable(seats, names: names, shape: shape);

  List<String> get playerNames {
    const fallback = [
      'You',
      'Alex',
      'Sam',
      'Jordan',
      'Riley',
      'Casey',
      'Quinn',
      'Morgan',
    ];
    return [
      for (var i = 0; i < seatCount; i++)
        i < seatNames.length && seatNames[i].trim().isNotEmpty
            ? seatNames[i].trim()
            : fallback[i],
    ];
  }

  String teamLabel(int teamId) {
    const names = ['Bone', 'Brick', 'Brass', 'Pine'];
    if (teamId >= 0 && teamId < names.length) return names[teamId];
    return 'Side ${teamId + 1}';
  }

  String get nightLine {
    final cards = '$handSize card${handSize == 1 ? '' : 's'}';
    final runs =
        '$runsToWin run${runsToWin == 1 ? '' : 's'}${partners ? ' a side' : ''}';
    return '${shape.padLabel(seatCount)}. $seatCount chairs. $cards. $runs. ${layout.padLabel}.';
  }

  RunRules copyWith({
    List<String>? seatNames,
    List<int>? seatTeams,
    RunShape? shape,
    RunLayout? layout,
    List<String?>? layoutCodes,
  }) {
    return RunRules(
      seatCount: seatCount,
      handSize: handSize,
      runsToWin: runsToWin,
      seatTeams: seatTeams ?? this.seatTeams,
      shape: shape ?? this.shape,
      seatNames: seatNames ?? this.seatNames,
      layout: layout ?? this.layout,
      layoutCodes: layoutCodes ?? this.layoutCodes,
    );
  }

  Map<String, Object?> toJson() => {
    'seatCount': seatCount,
    'handSize': handSize,
    'runsToWin': runsToWin,
    'seatTeams': seatTeams,
    'shape': shape.name,
    'seatNames': seatNames,
    'teamCount': teamCount,
    'partners': partners,
    'layout': layout.name,
    'layoutCodes': layoutCodes,
  };

  factory RunRules.fromJson(Map<String, dynamic> json) {
    final seats = json['seatCount'] as int;
    final shapeRaw = json['shape'] as String?;
    final shape = shapeRaw != null
        ? RunShapeId.parse(shapeRaw)
        : ((json['partners'] as bool? ?? false)
              ? RunShape.pairs
              : defaultShape(seats));
    final rawTeams = json['seatTeams'];
    final teams = rawTeams is List
        ? [for (final e in rawTeams) (e as num).toInt()]
        : teamsFor(
            seats,
            (json['partners'] as bool? ?? false)
                ? RunShape.pairs
                : RunShape.solo,
          );
    return RunRules(
      seatCount: seats,
      handSize: json['handSize'] as int? ?? handSizeFor(seats),
      runsToWin: json['runsToWin'] as int? ?? runsFor(seats, shape),
      seatTeams: teams,
      shape: shape,
      seatNames: [
        if (json['seatNames'] is List)
          for (final e in json['seatNames'] as List) e.toString(),
      ],
      layout: RunLayoutCopy.parse(json['layout'] as String?),
      layoutCodes: [
        if (json['layoutCodes'] is List)
          for (final e in json['layoutCodes'] as List)
            e == null ? null : e.toString(),
      ],
    );
  }
}
