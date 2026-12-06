import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TableSession> friendPlay() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2, seatId: 'host-1'),
    );
    await session.createFriendTable();
    session.match = FarkleMatch.newGame(
      HouseRules.official.copyWith(mode: PlayMode.friendAsync, humanCount: 2),
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    session.surface = AppSurface.play;
    return session;
  }

  Widget listen(TableSession session) {
    return MaterialApp(
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) => FarklePage(session: session),
      ),
    );
  }

  Future<void> wide(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1820, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('solo play has SCORE but no TALK', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    session.match = FarkleMatch.newGame(HouseRules.official);
    session.surface = AppSurface.play;
    await wide(tester);
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('score-plaque')), findsOneWidget);
    expect(find.byKey(const Key('talk-plaque')), findsNothing);
  });

  testWidgets('friends table shows TALK, canned, and a felt slip', (
    tester,
  ) async {
    final session = await friendPlay();
    await wide(tester);
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('talk-plaque')), findsOneWidget);
    await tester.tap(find.byKey(const Key('talk-plaque')));
    await tester.pump();
    expect(find.byKey(const Key('table-talk-pad')), findsOneWidget);
    expect(find.text('TABLE TALK'), findsOneWidget);
    expect(find.text('Nice bank.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('talk-canned-0')));
    await tester.pump();
    expect(session.talkPadOpen, isFalse);
    expect(session.tableTalk.beats, isNotEmpty);
    expect(find.byKey(const Key('table-talk-slip')), findsOneWidget);
    expect(find.textContaining('Nice bank.'), findsWidgets);
  });

  testWidgets('empty chair can take a note for when they sit', (tester) async {
    final session = await friendPlay();
    await session.roll();
    for (final die in session.match!.liveDice) {
      if (die.face == 1 || die.face == 5) {
        await session.toggleDie(die.id);
      }
    }
    await session.bank();
    expect(session.waitingForOtherChair, isTrue);
    expect(session.canLeaveChairNote, isTrue);

    await wide(tester);
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(find.byKey(const Key('empty-chair')), findsOneWidget);
    expect(find.byKey(const Key('empty-chair-talk')), findsOneWidget);
    await tester.tap(find.byKey(const Key('empty-chair-talk')));
    await tester.pump();
    expect(find.byKey(const Key('talk-chair-note')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('talk-chair-note')),
      'Dice are warm.',
    );
    await tester.tap(find.byKey(const Key('post-chair-note')));
    await tester.pump();
    expect(session.tableTalk.chairNoteFor('p1')!.text, 'Dice are warm.');
    expect(session.tableTalk.feltLine('p0', (_) => 'Blair'), isNull);

    session.guestProfile = const SeatProfile(
      displayName: 'Alex',
      chipIndex: 4,
      seatId: 'guest-1',
    );
    await session.sitAsOtherChair();
    await tester.pump();
    expect(session.feltTalkLine, contains('your chair'));
  });
}
