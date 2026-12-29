import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:lamp_table/ui/widgets/physics_dice.dart';
import 'package:lamp_table/ui/widgets/plaques.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TableSession> playSession({bool passAndPlay = false}) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      passAndPlay
          ? HouseRules.official.copyWith(mode: PlayMode.passAndPlay, humanCount: 2)
          : HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    match.roll();
    session.match = match;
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

  void phoneView(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
  }

  testWidgets('portrait phone: BANK, ROLL, LEAVE, SCORE are labeled and tappable', (
    tester,
  ) async {
    phoneView(tester);
    final session = await playSession();
    await tester.pumpWidget(listen(session));
    await tester.pump();

    expect(find.byKey(const Key('leave-table')), findsOneWidget);
    expect(find.text('LEAVE'), findsOneWidget);
    expect(find.byKey(const Key('score-plaque')), findsOneWidget);
    expect(find.text('SCORE'), findsOneWidget);
    expect(find.byKey(const Key('help-plaque')), findsOneWidget);
    expect(find.text('HELP'), findsWidgets);
    expect(find.byKey(const Key('sound-toggle')), findsOneWidget);
    expect(find.byKey(const Key('table-settings')), findsOneWidget);
    expect(find.byKey(const Key('bank-plaque')), findsOneWidget);
    expect(find.text('BANK'), findsOneWidget);
    expect(find.byKey(const Key('roll-plaque')), findsOneWidget);
    expect(find.text('ROLL'), findsOneWidget);
    expect(find.text('◆  ROLL  ◆'), findsNothing);
    expect(find.byIcon(Icons.logout), findsNothing);
    expect(find.byType(Icon), findsNothing);

    final bank = tester.getRect(find.byKey(const Key('bank-plaque')));
    final roll = tester.getRect(find.byKey(const Key('roll-plaque')));
    final leave = tester.getRect(find.byKey(const Key('leave-table')));
    final score = tester.getRect(find.byKey(const Key('score-plaque')));
    final screen = tester.view.physicalSize;

    expect(bank.height, greaterThanOrEqualTo(88));
    expect(roll.height, greaterThanOrEqualTo(88));
    expect(bank.width, greaterThanOrEqualTo(140));
    expect(roll.width, greaterThanOrEqualTo(140));
    expect(leave.height, greaterThanOrEqualTo(48));
    expect(score.height, greaterThanOrEqualTo(48));
    final speaker = tester.getRect(find.byKey(const Key('sound-toggle')));
    final gear = tester.getRect(find.byKey(const Key('table-settings')));
    final help = tester.getRect(find.byKey(const Key('help-plaque')));
    expect(speaker.overlaps(leave), isFalse);
    expect(gear.overlaps(help), isFalse);
    expect(speaker.overlaps(gear), isFalse);
    expect(gear.right, lessThanOrEqualTo(help.left + 0.5));
    expect(speaker.height, greaterThanOrEqualTo(44));
    expect(gear.height, greaterThanOrEqualTo(44));

    // Secondary chrome stays on the crown — does not sit under BANK/ROLL.
    expect(score.bottom, lessThan(bank.top - 24));
    expect(leave.bottom, lessThan(bank.top - 24));

    // Above the home-indicator inset.
    expect(bank.bottom, lessThanOrEqualTo(screen.height - 34 + 1));
    expect(roll.bottom, lessThanOrEqualTo(screen.height - 34 + 1));

    await tester.tap(find.byKey(const Key('score-plaque')));
    await tester.pump();
    expect(session.scorePadOpen, isTrue);
    expect(find.byKey(const Key('back-table')), findsOneWidget);
    expect(find.text('BACK'), findsOneWidget);
    await tester.tap(find.byKey(const Key('back-table')));
    await tester.pump();
    expect(session.scorePadOpen, isFalse);
  });

  testWidgets('portrait phone Hand to fills the screen after a bank', (
    tester,
  ) async {
    phoneView(tester);
    final session = await playSession(passAndPlay: true);
    final match = session.match!;
    for (final die in match.liveDice) {
      if (die.face == 1 || die.face == 5) match.toggleDie(die.id);
    }
    expect(match.bank(), isTrue);
    expect(match.phase, TurnPhase.handingOff);

    await tester.pumpWidget(listen(session));
    await tester.pump();

    expect(find.byKey(const Key('handoff-beat')), findsOneWidget);
    expect(find.text('Hand to'), findsOneWidget);
    expect(find.byKey(const Key('handoff-bar')), findsOneWidget);
    expect(find.textContaining("I'm"), findsOneWidget);
    final beat = tester.getSize(find.byKey(const Key('handoff-beat')));
    expect(beat.width, 390);
    expect(beat.height, 844);
    final bar = tester.getRect(find.byKey(const Key('handoff-bar')));
    expect(bar.height, greaterThanOrEqualTo(80));
    expect(bar.bottom, lessThanOrEqualTo(844 - 20));
  });

  testWidgets('landscape tablet still shows BANK / ROLL / LEAVE / SCORE', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1180, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final session = await playSession();
    await tester.pumpWidget(listen(session));
    await tester.pump();

    expect(find.text('LEAVE'), findsOneWidget);
    expect(find.text('SCORE'), findsOneWidget);
    expect(find.text('BANK'), findsOneWidget);
    expect(find.text('ROLL'), findsOneWidget);
    expect(find.text('◆  ROLL  ◆'), findsNothing);
    final bank = tester.getSize(find.byKey(const Key('bank-plaque')));
    expect(bank.height, greaterThanOrEqualTo(72));
    expect(bank.height, lessThan(96));
  });

  testWidgets('portrait phone: eight stands stay above the dice and BANK', (
    tester,
  ) async {
    phoneView(tester);
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 8,
      ),
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    match.roll();
    session.match = match;
    session.surface = AppSurface.play;
    await tester.pumpWidget(listen(session));
    await tester.pump();

    for (var i = 0; i < 8; i++) {
      expect(find.byKey(Key('score-stand-p$i')), findsOneWidget);
    }
    expect(find.text('MORGAN'), findsOneWidget);
    expect(find.text('RILEY'), findsOneWidget);
    expect(find.text('BANKED'), findsNothing);

    final lastStand = tester.getRect(find.byKey(const Key('score-stand-p7')));
    final bank = tester.getRect(find.byKey(const Key('bank-plaque')));
    expect(lastStand.bottom, lessThan(bank.top - 8));
    expect(find.byType(DicePourTable), findsOneWidget);
    final dice = tester.getRect(find.byType(DicePourTable));
    expect(dice.height, greaterThan(120));
    expect(dice.bottom, lessThanOrEqualTo(bank.top + 1));
  });

  testWidgets('8-seat Hand to keeps race and stands readable on the curtain', (
    tester,
  ) async {
    phoneView(tester);
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 8,
      ),
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    match.roll();
    for (final die in match.liveDice) {
      if (die.face == 1 || die.face == 5) match.toggleDie(die.id);
    }
    expect(match.bank(), isTrue);
    expect(match.phase, TurnPhase.handingOff);
    session.match = match;
    session.surface = AppSurface.play;

    await tester.pumpWidget(listen(session));
    await tester.pump();

    expect(find.byKey(const Key('handoff-beat')), findsOneWidget);
    expect(find.text('Hand to'), findsOneWidget);
    expect(find.byKey(const Key('handoff-bar')), findsOneWidget);
    expect(find.byKey(const Key('handoff-race-line')), findsOneWidget);
    for (var i = 0; i < 8; i++) {
      expect(find.byKey(Key('handoff-stand-p$i')), findsOneWidget);
    }
    expect(find.text('MORGAN'), findsWidgets);
    expect(find.text('RILEY'), findsWidgets);
    expect(find.text('ALEX'), findsWidgets);
    final stand = tester.getRect(find.byKey(const Key('handoff-stand-p0')));
    final beat = tester.getRect(find.byKey(const Key('handoff-beat')));
    expect(stand.top, greaterThanOrEqualTo(beat.top));
    expect(stand.bottom, lessThan(beat.bottom - 80));
    final bar = tester.getRect(find.byKey(const Key('handoff-bar')));
    expect(stand.bottom, lessThan(bar.top));

    await tester.tap(find.byKey(const Key('help-plaque')));
    await tester.pump();
    expect(find.byKey(const Key('help-sheet')), findsOneWidget);
    expect(find.textContaining('Official is simple'), findsOneWidget);
    final sheet = tester.getRect(find.byKey(const Key('help-sheet')));
    expect(sheet.width, greaterThan(200));
  });

  testWidgets('pre-roll tray keeps the cup empty — no fake settled toss', (
    tester,
  ) async {
    phoneView(tester);
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    session.match = FarkleMatch.newGame(
      HouseRules.official.copyWith(
        mode: PlayMode.passAndPlay,
        humanCount: 8,
      ),
    );
    session.surface = AppSurface.play;
    await tester.pumpWidget(listen(session));
    await tester.pump();
    expect(session.match!.phase, TurnPhase.awaitingRoll);
    expect(session.match!.dice.every((d) => d.face == null), isTrue);
    final pit = tester.widget<PhysicsDicePit>(find.byType(PhysicsDicePit));
    expect(pit.dice, isEmpty);
    expect(find.byKey(const Key('dice-cup')), findsOneWidget);
    expect(find.text('BANK'), findsOneWidget);
  });

  testWidgets('ROLL REST is two labeled lines, not diamonds', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: RollPlaque(label: 'ROLL REST', enabled: true, onTap: null),
        ),
      ),
    );
    expect(find.text('ROLL'), findsOneWidget);
    expect(find.text('REST'), findsOneWidget);
    expect(find.text('◆  ROLL REST  ◆'), findsNothing);
    expect(find.textContaining('◆'), findsNothing);
  });
}
