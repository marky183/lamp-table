import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/errors.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/games/farkle/farkle_command.dart';
import 'package:lamp_table/games/farkle/farkle_module.dart';
import 'package:lamp_table/transport/local_online_harness.dart';
import 'package:lamp_table/transport/network_status.dart';

void main() {
  const module = FarkleModule();
  late LocalOnlineBus bus;
  late ManualNetworkStatus network;
  late LocalOnlineTransport transport;
  late FarkleMatch match;

  final friendRules = HouseRules.official.copyWith(
    mode: PlayMode.friendAsync,
    humanCount: 2,
  );

  setUp(() async {
    bus = LocalOnlineBus();
    network = ManualNetworkStatus(online: true);
    transport = LocalOnlineTransport(bus: bus, network: network);
    match = FarkleMatch.newGame(
      friendRules,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    await transport.host(
      matchId: 'table-1',
      module: module,
      match: match,
      hostDeviceId: 'host',
      seatOwners: {'p0': 'host', 'p1': ''},
      inviteCode: 'SEAT01',
    );
    await transport.join(
      matchId: 'table-1',
      deviceId: 'guest',
      seatId: 'p1',
      displayName: 'Alex',
      module: module,
    );
  });

  test('the acting seat may roll and both copies see the same faces', () async {
    final env = await transport.submit(
      matchId: 'table-1',
      authorSeatId: 'p0',
      authorDeviceId: 'host',
      command: FarkleCommand.roll([1, 1, 1, 5, 2, 3]),
      module: module,
      expectedRevision: 1,
    );
    expect(env.revision, 2);
    expect(env.lastAuthorSeatId, 'p0');
    final seen = module.decode(env.state);
    expect(seen.dice.map((d) => d.face).toList(), [1, 1, 1, 5, 2, 3]);
    expect(seen.phase, TurnPhase.selecting);
  });

  test('not your turn is rejected and state does not move', () async {
    final before = await transport.load('table-1');
    await expectLater(
      transport.submit(
        matchId: 'table-1',
        authorSeatId: 'p1',
        authorDeviceId: 'guest',
        command: FarkleCommand.roll([1, 1, 1, 5, 2, 3]),
        module: module,
        expectedRevision: 1,
      ),
      throwsA(isA<NotYourTurn>()),
    );
    final after = await transport.load('table-1');
    expect(after!.revision, before!.revision);
    final frozen = module.decode(after.state);
    expect(frozen.phase, TurnPhase.awaitingRoll);
    expect(frozen.dice.every((d) => d.face == null), isTrue);
  });

  test('a device that does not own the chair is rejected', () async {
    await expectLater(
      transport.submit(
        matchId: 'table-1',
        authorSeatId: 'p0',
        authorDeviceId: 'guest',
        command: FarkleCommand.roll([1, 1, 1, 5, 2, 3]),
        module: module,
        expectedRevision: 1,
      ),
      throwsA(isA<NotYourSeat>()),
    );
  });

  test('stale revision is rejected', () async {
    await transport.submit(
      matchId: 'table-1',
      authorSeatId: 'p0',
      authorDeviceId: 'host',
      command: FarkleCommand.roll([1, 1, 1, 5, 2, 3]),
      module: module,
      expectedRevision: 1,
    );
    await expectLater(
      transport.submit(
        matchId: 'table-1',
        authorSeatId: 'p0',
        authorDeviceId: 'host',
        command: FarkleCommand.toggleDie(0),
        module: module,
        expectedRevision: 1,
      ),
      throwsA(isA<RevisionConflict>()),
    );
  });

  test('module itself rejects the other chair without a transport', () {
    final local = FarkleMatch.newGame(
      friendRules,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    expect(
      () => module.apply(
        match: local,
        command: FarkleCommand.roll([1, 1, 1, 5, 2, 3]),
        authorSeatId: 'p1',
      ),
      throwsA(isA<NotYourTurn>()),
    );
    expect(local.phase, TurnPhase.awaitingRoll);
  });
}
