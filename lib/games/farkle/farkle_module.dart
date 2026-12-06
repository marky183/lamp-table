import '../../engine/dice_rng.dart';
import '../../engine/errors.dart';
import '../../engine/game_module.dart';
import '../../engine/house_rules.dart';
import '../../engine/match.dart';
import 'farkle_command.dart';

/// Farkle as a [GameModule]. Same rules object the UI already plays.
class FarkleModule implements GameModule {
  const FarkleModule();

  static const gameId = 'farkle';

  @override
  String get id => gameId;

  @override
  String get displayName => 'Farkle';

  @override
  FarkleMatch newMatch(Object setup, {Object? rng}) {
    if (setup is! HouseRules) {
      throw IllegalCommand(
        'Farkle deal needs HouseRules, got ${setup.runtimeType}',
      );
    }
    return FarkleMatch.newGame(setup, rng: rng is DiceRng ? rng : null);
  }

  @override
  Map<String, Object?> encode(Object match) {
    return asFarkle(match).toJson();
  }

  @override
  FarkleMatch decode(Map<String, dynamic> json, {Object? rng}) {
    return FarkleMatch.fromJson(json, rng: rng is DiceRng ? rng : null);
  }

  @override
  String actorSeatId(Object match) => asFarkle(match).actor.id;

  @override
  bool isOver(Object match) => asFarkle(match).isOver;

  @override
  bool isAiSeat(Object match, String seatId) {
    final m = asFarkle(match);
    for (final p in m.players) {
      if (p.id == seatId) return p.isAi;
    }
    return false;
  }

  @override
  List<String> seatIds(Object match) =>
      asFarkle(match).players.map((p) => p.id).toList(growable: false);

  @override
  FarkleMatch apply({
    required Object match,
    required Map<String, Object?> command,
    required String authorSeatId,
  }) {
    final m = asFarkle(match);
    final action = command['action'] as String? ?? '';

    // Rename is host/self metadata, not a turn action.
    if (action == FarkleCommand.actionRenameSeat) {
      final seatId = command['seatId'] as String? ?? '';
      final name = (command['name'] as String? ?? '').trim();
      if (name.length < 2) throw const IllegalCommand('name too short');
      FarklePlayer? player;
      for (final p in m.players) {
        if (p.id == seatId) player = p;
      }
      if (player == null) throw IllegalCommand('no seat $seatId');
      player.name = name;
      return m;
    }

    if (action == FarkleCommand.actionApplyRules) {
      if (m.actor.id != authorSeatId) {
        throw NotYourTurn(actorSeatId: m.actor.id, authorSeatId: authorSeatId);
      }
      final raw = command['rules'];
      if (raw is! Map) throw const IllegalCommand('rules missing');
      final next = HouseRules.fromJson(Map<String, dynamic>.from(raw));
      if (!m.applyUnlockedRules(next)) {
        throw const IllegalCommand('rules are locked');
      }
      return m;
    }

    if (m.isOver) throw const IllegalCommand('the pad is closed');
    if (m.actor.id != authorSeatId) {
      throw NotYourTurn(actorSeatId: m.actor.id, authorSeatId: authorSeatId);
    }

    final ok = switch (action) {
      FarkleCommand.actionRoll => m.roll(faces: _faces(command)),
      FarkleCommand.actionToggleDie => m.toggleDie(_dieId(command)),
      FarkleCommand.actionBank => m.bank(),
      FarkleCommand.actionAckFarkle => m.acknowledgeFarkle(),
      FarkleCommand.actionAckHandoff => m.acknowledgeHandoff(),
      FarkleCommand.actionBust => m.bust(),
      _ => throw IllegalCommand('unknown action $action'),
    };
    if (!ok) throw IllegalCommand('rejected $action');
    return m;
  }

  static FarkleMatch asFarkle(Object match) {
    if (match is FarkleMatch) return match;
    throw IllegalCommand('expected FarkleMatch, got ${match.runtimeType}');
  }

  static List<int>? _faces(Map<String, Object?> command) {
    final raw = command['faces'];
    if (raw == null) return null;
    if (raw is! List) throw const IllegalCommand('faces must be a list');
    return raw.map((e) => (e as num).toInt()).toList();
  }

  static int _dieId(Map<String, Object?> command) {
    final raw = command['dieId'];
    if (raw is! num) throw const IllegalCommand('dieId missing');
    return raw.toInt();
  }
}
