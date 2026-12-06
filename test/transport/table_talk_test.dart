import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/errors.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/games/farkle/farkle_command.dart';
import 'package:lamp_table/games/farkle/farkle_module.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/transport/local_online_harness.dart';
import 'package:lamp_table/transport/match_envelope.dart';
import 'package:lamp_table/transport/network_status.dart';
import 'package:lamp_table/transport/table_talk.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sanitize trims, collapses, and caps a note', () {
    expect(TableTalk.sanitize('  Nice   bank.  '), 'Nice bank.');
    expect(TableTalk.sanitize('x' * 90).length, TableTalk.maxNoteChars);
  });

  test('chair notes replace the previous note for that seat', () {
    var talk = const TableTalk();
    talk = talk.plus(
      TableTalkBeat(
        id: 'a',
        fromSeatId: 'p0',
        text: 'Come sit.',
        kind: TableTalkKind.chair,
        at: DateTime.utc(2026, 9, 4, 12),
        forSeatId: 'p1',
      ),
    );
    talk = talk.plus(
      TableTalkBeat(
        id: 'b',
        fromSeatId: 'p0',
        text: 'Dice are warm.',
        kind: TableTalkKind.chair,
        at: DateTime.utc(2026, 9, 4, 12, 1),
        forSeatId: 'p1',
      ),
    );
    expect(talk.beats, hasLength(1));
    expect(talk.chairNoteFor('p1')!.text, 'Dice are warm.');
  });

  test('felt line hides chair notes meant for someone else', () {
    final talk = const TableTalk().plus(
      TableTalkBeat(
        id: 'c',
        fromSeatId: 'p0',
        text: 'For Alex.',
        kind: TableTalkKind.chair,
        at: DateTime.utc(2026, 9, 4),
        forSeatId: 'p1',
      ),
    );
    expect(talk.feltLine('p0', (id) => id), isNull);
    expect(talk.feltLine('p1', (id) => 'Blair'), contains('your chair'));
  });

  test('empty text is illegal', () {
    expect(
      () => const TableTalk().plus(
        TableTalkBeat(
          id: 'z',
          fromSeatId: 'p0',
          text: '   ',
          kind: TableTalkKind.note,
          at: DateTime.utc(2026, 9, 4),
        ),
      ),
      throwsA(isA<IllegalCommand>()),
    );
  });

  test('envelope JSON keeps talk without bumping on patchTalk', () async {
    const module = FarkleModule();
    final network = ManualNetworkStatus(online: true);
    final bus = LocalOnlineBus();
    final transport = LocalOnlineTransport(bus: bus, network: network);
    final match = FarkleMatch.newGame(
      HouseRules.official.copyWith(mode: PlayMode.friendAsync),
    );
    final hosted = await transport.host(
      matchId: 'talk-1',
      module: module,
      match: match,
      hostDeviceId: 'host',
      seatOwners: {'p0': 'host', 'p1': ''},
      inviteCode: 'K7M2',
    );
    expect(hosted.talk.isEmpty, isTrue);
    final next = await transport.patchTalk(
      matchId: hosted.matchId,
      authorSeatId: 'p0',
      authorDeviceId: 'host',
      beat: TableTalkBeat(
        id: 'n1',
        fromSeatId: 'p0',
        text: 'Come sit.',
        kind: TableTalkKind.chair,
        at: DateTime.utc(2026, 9, 4, 13),
        forSeatId: 'p1',
      ),
    );
    expect(next.revision, hosted.revision);
    expect(next.talk.chairNoteFor('p1')!.text, 'Come sit.');

    final rolled = await transport.submit(
      matchId: hosted.matchId,
      authorSeatId: 'p0',
      authorDeviceId: 'host',
      command: FarkleCommand.roll([1, 5, 2, 3, 4, 6]),
      module: module,
      expectedRevision: next.revision,
    );
    expect(rolled.revision, hosted.revision + 1);
    expect(rolled.talk.chairNoteFor('p1')!.text, 'Come sit.');

    final copy = MatchEnvelope.fromJson(MatchEnvelope.jsonMap(rolled.toJson()));
    expect(copy.talk.chairNoteFor('p1')!.text, 'Come sit.');
  });

  test('two seats share talk without a revision fight', () async {
    SharedPreferences.setMockInitialValues({});
    final network = ManualNetworkStatus(online: true);
    final bus = LocalOnlineBus();

    Future<TableSession> seat(String id) async {
      final store = TableStore();
      await store.init();
      return TableSession(
          store,
          network: network,
          online: LocalOnlineTransport(bus: bus, network: network),
          deviceId: id,
        )
        ..thinkPause = Duration.zero
        ..tossPause = Duration.zero;
    }

    final host = await seat('host');
    final guest = await seat('guest');
    host.draft = HouseRules.official.copyWith(mode: PlayMode.friendAsync);
    await host.dealMeIn();
    await guest.joinFriendMatch(host.inviteCode!, displayName: 'Alex');
    await Future<void>.delayed(Duration.zero);

    expect(host.tableTalkEnabled, isTrue);
    expect(guest.tableTalkEnabled, isTrue);
    expect(host.canReactAtTable, isTrue);
    expect(guest.canReactAtTable, isFalse);

    final before = host.envelope!.revision;
    await host.postTableTalk(text: 'Your toss.', kind: TableTalkKind.reaction);
    await Future<void>.delayed(Duration.zero);
    expect(host.envelope!.revision, before);
    expect(guest.feltTalkLine, contains('Your toss.'));
    expect(guest.envelope!.revision, before);
  });
}
