import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/games/catalog.dart';
import 'package:lamp_table/net/friend_table.dart';
import 'package:lamp_table/net/line_status.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/transport/match_envelope.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TableSession session;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2, seatId: 'host-1'),
    );
  });

  test('Farkle and Run are unlocked; 31 stays in the drawer', () {
    expect(GameCatalog.farkle.unlocked, isTrue);
    expect(GameCatalog.farkle.id, 'farkle');
    expect(GameCatalog.run.unlocked, isTrue);
    expect(GameCatalog.run.id, 'run');
    expect(const GameCatalog().byId('thirty-one').unlocked, isFalse);
  });

  test('invite codes are four readable characters', () {
    final code = InviteCode.mint();
    expect(code.length, 4);
    expect(RegExp(r'^[A-HJ-NP-Z2-9]+$').hasMatch(code), isTrue);
  });

  test('create friend table seats an empty second chair', () async {
    final err = await session.createFriendTable();
    expect(err, isNull);
    expect(session.onlineAsync, isTrue);
    expect(session.friendTable!.guestEmpty, isTrue);
    expect(session.friendTable!.host.displayName, 'Blair');
    expect(session.friendTable!.gameId, 'farkle');
  });

  test('airplane blocks a new shared table and still deals offline', () async {
    await session.setLineUp(false);
    final err = await session.createFriendTable();
    expect(err, isNotNull);
    expect(session.onlineAsync, isFalse);
    await session.dealMeIn();
    expect(session.match, isNotNull);
    expect(session.match!.players.last.name, 'Lamp');
    expect(session.transport.kind, TransportKind.offline);
  });

  test('airplane on an open shared table falls back to local play', () async {
    await session.createFriendTable();
    await session.dealMeIn();
    expect(session.onlineAsync, isTrue);
    await session.setLineUp(false);
    expect(session.onlineAsync, isFalse);
    expect(session.match, isNotNull);
    expect(session.transport.kind, TransportKind.offline);
  });

  test('host turn then empty chair; guest seat can take the pad', () async {
    await session.createFriendTable();
    session.match = FarkleMatch.newGame(
      HouseRules.official.copyWith(mode: PlayMode.passAndPlay, humanCount: 2),
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    session.surface = AppSurface.play;
    await session.roll();
    for (final die in session.match!.liveDice) {
      if (die.face == 1 || die.face == 5) {
        await session.toggleDie(die.id);
      }
    }
    await session.bank();
    expect(session.match!.phase, TurnPhase.awaitingRoll);
    expect(session.match!.actor.id, 'p1');
    expect(session.waitingForOtherChair, isTrue);
    expect(session.canHumanAct, isFalse);

    session.guestProfile = const SeatProfile(
      displayName: 'Alex',
      chipIndex: 4,
      seatId: 'guest-1',
    );
    await session.sitAsOtherChair();
    expect(session.localChair.name, 'guest');
    expect(session.friendTable!.guestEmpty, isFalse);
    expect(session.waitingForOtherChair, isFalse);
    expect(session.isMySeat, isTrue);
    expect(session.labelFor(session.match!.actor), 'Alex');
  });

  test('join a missing code does not brick the local table', () async {
    await session.dealMeIn();
    final before = session.match;
    final err = await session.joinFriendTable('ZZZZ');
    expect(err, isNotNull);
    expect(identical(session.match, before), isTrue);
    expect(session.onlineAsync, isFalse);
  });

  test('line status defaults up so offline play is unchanged', () {
    expect(LineStatus().up, isTrue);
  });
}
