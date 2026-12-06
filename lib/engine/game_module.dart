import 'errors.dart';

/// A table game the shell can host. Pure rules — no Flutter, no I/O.
///
/// Farkle is the first [GameModule]. The next game implements this and
/// drops into `session/` + `transport/` without a new networking stack.
abstract class GameModule {
  const GameModule();

  String get id;

  String get displayName;

  /// Deal a fresh match. [setup] is game-specific (Farkle: [HouseRules]).
  Object newMatch(Object setup, {Object? rng});

  Map<String, Object?> encode(Object match);

  Object decode(Map<String, dynamic> json, {Object? rng});

  String actorSeatId(Object match);

  bool isOver(Object match);

  bool isAiSeat(Object match, String seatId);

  List<String> seatIds(Object match);

  /// Apply [command] authored by [authorSeatId].
  ///
  /// Throws [NotYourTurn] or [IllegalCommand]. Mutates [match] in place
  /// and returns it so offline play keeps a single live instance.
  Object apply({
    required Object match,
    required Map<String, Object?> command,
    required String authorSeatId,
  });
}

/// Registry the shell uses so `main.dart` does not import every game.
class GameCatalog {
  GameCatalog(List<GameModule> modules)
    : _byId = {for (final m in modules) m.id: m};

  final Map<String, GameModule> _byId;

  GameModule must(String id) {
    final module = _byId[id];
    if (module == null) throw UnknownGame(id);
    return module;
  }

  GameModule? operator [](String id) => _byId[id];

  Iterable<GameModule> get all => _byId.values;
}
