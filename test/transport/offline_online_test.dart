import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/errors.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/games/farkle/farkle_command.dart';
import 'package:lamp_table/games/farkle/farkle_module.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/transport/firebase_transport.dart';
import 'package:lamp_table/transport/local_online_harness.dart';
import 'package:lamp_table/transport/network_status.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ManualNetworkStatus network;
  late LocalOnlineBus bus;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    network = ManualNetworkStatus(online: true);
    bus = LocalOnlineBus();
    LocalOnlineBus.shared.reset();
  });

  Future<TableSession> seat(String deviceId) async {
    final store = TableStore();
    await store.init();
    return TableSession(
        store,
        network: network,
        online: LocalOnlineTransport(bus: bus, network: network),
        deviceId: deviceId,
      )
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
  }

  test('airplane: You vs Lamp still deals and rolls', () async {
    network.setOnline(false);
    final you = await seat('phone');
    you.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    you.surface = AppSurface.play;
    await you.roll();
    expect(you.match!.phase, TurnPhase.selecting);
    expect(you.match!.dice.map((d) => d.face).toList(), [1, 1, 1, 5, 2, 3]);
    expect(you.canActNow, isTrue);
  });

  test('airplane: pass-and-play still hands the phone', () async {
    network.setOnline(false);
    final table = await seat('phone');
    table.draft = HouseRules.official.copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: 2,
    );
    table.match = FarkleMatch.newGame(
      table.draft,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    table.surface = AppSurface.play;
    await table.roll();
    for (final die in table.match!.liveDice) {
      if (die.face == 1 || die.face == 5) {
        await table.toggleDie(die.id);
      }
    }
    await table.bank();
    expect(table.match!.phase, TurnPhase.handingOff);
    expect(table.match!.actor.name, 'Alex');
  });

  test('airplane: friend async will not deal', () async {
    network.setOnline(false);
    final host = await seat('host');
    host.draft = HouseRules.official.copyWith(mode: PlayMode.friendAsync);
    await host.dealMeIn();
    expect(host.match, isNull);
    expect(host.onlineDegraded, isTrue);
    expect(host.surface, isNot(AppSurface.play));
  });

  test('two seats share one engine; guest cannot toss out of turn', () async {
    final host = await seat('host');
    final guest = await seat('guest');
    host.draft = HouseRules.official.copyWith(mode: PlayMode.friendAsync);
    await host.dealMeIn();
    expect(host.inviteCode, isNotEmpty);
    await guest.joinFriendMatch(host.inviteCode!, displayName: 'Alex');
    await Future<void>.delayed(Duration.zero);

    expect(guest.match!.players[1].name, 'Alex');
    expect(host.isLocalTurn, isTrue);
    expect(guest.isLocalTurn, isFalse);
    expect(guest.waitingOnFriend, isTrue);
    expect(guest.canActNow, isFalse);

    final guestRevision = guest.envelope!.revision;
    await guest.roll();
    expect(guest.envelope!.revision, guestRevision);
    expect(guest.match!.phase, TurnPhase.awaitingRoll);

    await host.roll();
    await Future<void>.delayed(Duration.zero);
    expect(host.envelope!.revision, greaterThan(guestRevision));
    expect(guest.envelope!.revision, host.envelope!.revision);
    expect(host.match!.phase, isNot(TurnPhase.awaitingRoll));
    expect(
      guest.match!.dice.map((d) => d.face).toList(),
      host.match!.dice.map((d) => d.face).toList(),
    );
  });

  test(
    'airplane pauses an open friend-async table but keeps the pad',
    () async {
      const module = FarkleModule();
      final transport = LocalOnlineTransport(bus: bus, network: network);
      final match = FarkleMatch.newGame(
        HouseRules.official.copyWith(mode: PlayMode.friendAsync),
      );
      await transport.host(
        matchId: 'air-1',
        module: module,
        match: match,
        hostDeviceId: 'host',
        seatOwners: {'p0': 'host', 'p1': 'guest'},
      );
      network.setOnline(false);
      await expectLater(
        transport.submit(
          matchId: 'air-1',
          authorSeatId: 'p0',
          authorDeviceId: 'host',
          command: FarkleCommand.roll([1, 1, 1, 5, 2, 3]),
          module: module,
        ),
        throwsA(isA<TransportOffline>()),
      );
      final kept = await transport.load('air-1');
      expect(kept, isNotNull);
      expect(module.decode(kept!.state).phase, TurnPhase.awaitingRoll);
    },
  );

  test(
    'Firebase stub refuses online work and still fails closed offline',
    () async {
      final firebase = FirebaseTransport(network: network);
      expect(FirebaseTransport.isConfigured, isFalse);
      await expectLater(
        firebase.submit(
          matchId: 'x',
          authorSeatId: 'p0',
          authorDeviceId: 'host',
          command: FarkleCommand.roll(),
          module: const FarkleModule(),
        ),
        throwsA(isA<FirebaseNotConfigured>()),
      );
      network.setOnline(false);
      await expectLater(
        firebase.submit(
          matchId: 'x',
          authorSeatId: 'p0',
          authorDeviceId: 'host',
          command: FarkleCommand.roll(),
          module: const FarkleModule(),
        ),
        throwsA(isA<TransportOffline>()),
      );
    },
  );

  test('profile and house rules still persist locally while offline', () async {
    network.setOnline(false);
    final store = TableStore();
    await store.init();
    final session = TableSession(store, network: network, deviceId: 'phone');
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 3),
    );
    session.editDraft(HouseRules.kids);
    expect(session.draft.playTo, 5000);

    final again = TableSession(store, network: network, deviceId: 'phone');
    await again.hydrate();
    expect(again.profile.name, 'Blair');
    expect(again.draft.playTo, 5000);
    expect(again.surface, AppSurface.room);
  });
}
