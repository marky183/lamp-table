import '../../engine/card_rng.dart';
import '../../engine/errors.dart';
import '../../engine/game_module.dart';
import '../../engine/run_card.dart';
import '../../engine/run_match.dart';
import '../../engine/run_rules.dart';
import 'run_command.dart';

/// Run as a [GameModule]. Id is name-agnostic pending store clearance.
///
/// Friend-async later carries the board picture on the table envelope
/// ([RunMatch.board] codes + layout). Offline already persists them.
class RunModule implements GameModule {
  const RunModule();

  static const gameId = 'run';

  @override
  String get id => gameId;

  @override
  String get displayName => 'Run';

  @override
  RunMatch newMatch(Object setup, {Object? rng}) {
    if (setup is! RunRules) {
      throw IllegalCommand('Run deal needs RunRules, got ${setup.runtimeType}');
    }
    return RunMatch.newGame(setup, rng: rng is CardRng ? rng : null);
  }

  @override
  Map<String, Object?> encode(Object match) => asRun(match).toJson();

  @override
  RunMatch decode(Map<String, dynamic> json, {Object? rng}) {
    return RunMatch.fromJson(json, rng: rng is CardRng ? rng : null);
  }

  @override
  String actorSeatId(Object match) => asRun(match).actor.id;

  @override
  bool isOver(Object match) => asRun(match).isOver;

  @override
  bool isAiSeat(Object match, String seatId) {
    final m = asRun(match);
    for (final p in m.players) {
      if (p.id == seatId) return p.isAi;
    }
    return false;
  }

  @override
  List<String> seatIds(Object match) =>
      asRun(match).players.map((p) => p.id).toList(growable: false);

  @override
  RunMatch apply({
    required Object match,
    required Map<String, Object?> command,
    required String authorSeatId,
  }) {
    final m = asRun(match);
    final action = command['action'] as String? ?? '';

    if (action == RunCommand.actionAckHandoff) {
      if (!m.acknowledgeHandoff()) {
        throw const IllegalCommand('rejected ackHandoff');
      }
      return m;
    }

    if (m.isOver) throw const IllegalCommand('the board is closed');
    if (m.actor.id != authorSeatId) {
      throw NotYourTurn(actorSeatId: m.actor.id, authorSeatId: authorSeatId);
    }

    final cardRaw = command['card'] as String? ?? '';
    final card = cardRaw.isEmpty ? null : RunCard.parse(cardRaw);
    final row = (command['row'] as num?)?.toInt();
    final col = (command['col'] as num?)?.toInt();

    final ok = switch (action) {
      RunCommand.actionPlay =>
        card != null &&
            row != null &&
            col != null &&
            m.playCard(card, BoardCoord(row, col)),
      RunCommand.actionRemove =>
        card != null &&
            row != null &&
            col != null &&
            m.removeChip(card, BoardCoord(row, col)),
      RunCommand.actionExchange => card != null && m.exchangeDead(card),
      _ => throw IllegalCommand('unknown action $action'),
    };
    if (!ok) throw IllegalCommand('rejected $action');
    return m;
  }

  static RunMatch asRun(Object match) {
    if (match is RunMatch) return match;
    throw IllegalCommand('expected RunMatch, got ${match.runtimeType}');
  }
}
