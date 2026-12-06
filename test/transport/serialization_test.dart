import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/games/farkle/farkle_command.dart';
import 'package:lamp_table/games/farkle/farkle_module.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/transport/match_envelope.dart';
import 'package:lamp_table/transport/offline_transport.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const module = FarkleModule();

  MatchEnvelope envelopeFor(FarkleMatch match, {int revision = 0}) {
    return MatchEnvelope(
      matchId: 'm-roundtrip',
      gameId: FarkleModule.gameId,
      revision: revision,
      seatOwners: {for (final p in match.players) p.id: 'device-a'},
      hostDeviceId: 'device-a',
      lastAuthorSeatId: 'p0',
      state: MatchEnvelope.jsonMap(module.encode(match)),
      kind: TransportKind.offline,
      updatedAt: DateTime.utc(2026, 9, 4, 8),
      inviteCode: 'ABC123',
    );
  }

  test('FarkleMatch json survives a mid-turn hold', () {
    final m = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([5, 5, 5, 2, 3, 4]),
    );
    m.roll();
    for (final die in m.liveDice) {
      if (die.face == 5) m.toggleDie(die.id);
    }
    final copy = module.decode(MatchEnvelope.jsonMap(module.encode(m)));
    expect(copy.phase, TurnPhase.selecting);
    expect(copy.pendingTurnTotal, 500);
    expect(
      copy.dice.map((d) => d.face).toList(),
      m.dice.map((d) => d.face).toList(),
    );
    expect(
      copy.dice.map((d) => d.selected).toList(),
      m.dice.map((d) => d.selected).toList(),
    );
    expect(copy.rules, m.rules);
  });

  test('MatchEnvelope round-trips through JSON', () {
    final m = FarkleMatch.newGame(
      HouseRules.official.copyWith(mode: PlayMode.friendAsync),
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    module.apply(
      match: m,
      command: FarkleCommand.roll([1, 1, 1, 5, 2, 3]),
      authorSeatId: 'p0',
    );
    final env = envelopeFor(m, revision: 4);
    final copy = MatchEnvelope.fromJson(MatchEnvelope.jsonMap(env.toJson()));
    expect(copy.matchId, 'm-roundtrip');
    expect(copy.gameId, 'farkle');
    expect(copy.revision, 4);
    expect(copy.seatOwners, {'p0': 'device-a', 'p1': 'device-a'});
    expect(copy.kind, TransportKind.offline);
    expect(copy.inviteCode, 'ABC123');
    expect(copy.talk.isEmpty, isTrue);
    final restored = module.decode(copy.state);
    expect(restored.phase, TurnPhase.selecting);
    expect(restored.dice.map((d) => d.face).toList(), [1, 1, 1, 5, 2, 3]);
  });

  test('legacy bare match json still hydrates as an envelope', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final m = FarkleMatch.newGame(
      HouseRules.kids,
      rng: ScriptedDiceRng([5, 2, 3, 4, 6, 2]),
    );
    m.roll();
    await store.saveMatch(m);
    final env = await store.loadEnvelope(deviceId: 'phone-1');
    expect(env, isNotNull);
    final copy = await store.loadMatch();
    expect(copy!.phase, TurnPhase.selecting);
    expect(copy.rules.playTo, 5000);
  });

  test('envelope persist then load keeps revision and owners', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final m = FarkleMatch.newGame(HouseRules.official);
    final env = envelopeFor(m, revision: 7);
    await store.saveEnvelope(env);
    final loaded = await store.loadEnvelope(deviceId: 'device-a');
    expect(loaded!.revision, 7);
    expect(loaded.seatOwners['p0'], 'device-a');
    expect(loaded.gameId, 'farkle');
  });

  test('OfflineTransport submit then encode equals the live match', () async {
    final transport = OfflineTransport();
    final m = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    final hosted = await transport.host(
      matchId: 'local-1',
      module: module,
      match: m,
      hostDeviceId: 'device-a',
      seatOwners: {'p0': 'device-a', 'p1': 'device-a'},
    );
    final next = await transport.submit(
      matchId: hosted.matchId,
      authorSeatId: 'p0',
      authorDeviceId: 'device-a',
      command: FarkleCommand.roll([1, 1, 1, 5, 2, 3]),
      module: module,
      expectedRevision: 0,
    );
    expect(next.revision, 1);
    expect(next.lastAuthorSeatId, 'p0');
    final copy = module.decode(next.state);
    expect(
      copy.dice.map((d) => d.face).toList(),
      m.dice.map((d) => d.face).toList(),
    );
    expect(identical(transport.liveMatch, m), isTrue);
  });

  test('device and match ids mint without a JS-overflow salt', () {
    // dart2js: 1 << 32 == 0, so Random.nextInt(1 << 32) crashes hydrate.
    expect(idSaltMax, greaterThan(0));
    expect(idSaltMax, lessThanOrEqualTo(0x7fffffff));
    final device = newDeviceId();
    final match = newMatchId();
    expect(device, startsWith('d-'));
    expect(match, startsWith('m-'));
    expect(device, isNot(equals(newDeviceId())));
  });

  test('first hydrate mints a device id and still opens the title', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final id = await store.loadOrCreateDeviceId();
    expect(id, startsWith('d-'));
    expect(await store.loadOrCreateDeviceId(), id);
  });
}
