import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/dice_rng.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:lamp_table/ui/home/home_room_page.dart';
import 'package:lamp_table/ui/widgets/physics_dice.dart';
import 'package:lamp_table/ui/widgets/plaques.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ivory dice paint a three-stop gradient without crashing', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CustomPaint(
              size: const Size(56, 56),
              painter: IvoryDiePainter(face: 5, held: false),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: CustomPaint(
              size: const Size(56, 56),
              painter: IvoryDiePainter(face: 1, held: true),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: IvoryDie(
              face: 1,
              held: false,
              hint: true,
              angle: 0,
              blur: 0,
              size: 56,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byType(IvoryDie), findsOneWidget);
  });

  testWidgets('rail plaques are engraved in the wood', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RailPlaque(label: 'FRIENDS', onTap: () {}),
        ),
      ),
    );
    expect(find.text('FRIENDS'), findsOneWidget);
  });

  testWidgets('Official opening bank reaches Hand to', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      HouseRules.official.copyWith(mode: PlayMode.passAndPlay, humanCount: 2),
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    match.roll();
    expect(match.holdCaption, contains('Tap dice that score'));
    expect(match.rollLabel, 'ROLL');
    expect(match.canBank, isFalse);
    for (final die in match.liveDice) {
      if (die.face == 1 || die.face == 5) match.toggleDie(die.id);
    }
    expect(match.pendingTurnTotal, 1050);
    expect(match.canBank, isTrue);
    expect(match.rollLabel, 'ROLL REST');
    expect(match.bank(), isTrue);
    expect(match.phase, TurnPhase.handingOff);
    session.match = match;
    session.surface = AppSurface.play;

    await tester.pumpWidget(MaterialApp(home: FarklePage(session: session)));
    await tester.pump();
    expect(find.byKey(const Key('handoff-beat')), findsOneWidget);
    expect(find.text('Hand to'), findsOneWidget);
    expect(find.byKey(const Key('handoff-bar')), findsOneWidget);
  });

  testWidgets('pass-and-play handoff fills the screen', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final rules = HouseRules.official.copyWith(
      mode: PlayMode.passAndPlay,
      humanCount: 2,
    );
    final match = FarkleMatch.newGame(
      rules,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    match.roll();
    for (final die in match.liveDice) {
      if (die.face == 1 || die.face == 5) match.toggleDie(die.id);
    }
    match.bank();
    expect(match.phase, TurnPhase.handingOff);
    session.match = match;
    session.surface = AppSurface.play;

    await tester.pumpWidget(MaterialApp(home: FarklePage(session: session)));
    await tester.pump();

    expect(find.byKey(const Key('handoff-beat')), findsOneWidget);
    expect(find.text('Hand to'), findsOneWidget);
    expect(find.text('Alex'), findsOneWidget);
    expect(find.byKey(const Key('handoff-bar')), findsOneWidget);
    expect(find.textContaining("I'm Alex"), findsOneWidget);
    final beat = tester.getSize(find.byKey(const Key('handoff-beat')));
    final screen = tester.getSize(find.byType(MaterialApp));
    expect(beat.width, screen.width);
    expect(beat.height, screen.height);

    final youBefore = match.players.first.score;
    await tester.tap(find.text('Scores stay on the pads.'));
    await tester.pump();
    expect(match.phase, TurnPhase.handingOff);
    expect(match.players.first.score, youBefore);
    expect(match.canRoll, isFalse);
  });

  testWidgets('BANK and ROLL are riveted plaques', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              BankPlaque(
                label: 'BANK',
                amount: '400',
                enabled: true,
                onTap: () {},
              ),
              RollPlaque(label: 'ROLL', enabled: true, onTap: () {}),
            ],
          ),
        ),
      ),
    );
    expect(find.text('BANK'), findsOneWidget);
    expect(find.text('400'), findsOneWidget);
    expect(find.text('ROLL'), findsOneWidget);
    expect(find.text('◆  ROLL  ◆'), findsNothing);
    expect(find.text('◆  ◆  ◆'), findsNothing);
  });

  testWidgets('home tray opens house rules even with a match in progress', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store);
    session.match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 2, 3, 4, 5, 6]),
    );
    session.match!.roll();
    expect(session.match!.rulesLocked, isTrue);

    await tester.pumpWidget(MaterialApp(home: HomeRoomPage(session: session)));
    await tester.pump();
    expect(find.byKey(const Key('house-tray')), findsOneWidget);
    expect(find.textContaining('Lift the tray to sit back'), findsOneWidget);
    await tester.tap(find.byKey(const Key('house-tray')));
    await tester.pump();
    expect(session.surface, AppSurface.play);
  });

  testWidgets('ROLL stays ROLL until a legal hold exists', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([5, 5, 2, 3, 4, 5]),
    );
    match.roll();
    session.match = match;
    session.surface = AppSurface.play;

    await tester.pumpWidget(MaterialApp(home: FarklePage(session: session)));
    await tester.pump();
    expect(find.textContaining('Tap dice that score'), findsOneWidget);
    expect(find.text('ROLL'), findsOneWidget);
    expect(find.text('◆  ROLL  ◆'), findsNothing);
    expect(find.textContaining('HOLD'), findsNothing);
  });

  testWidgets('first Official hand can hold scoring dice and bank 500+', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    final match = FarkleMatch.newGame(
      HouseRules.official,
      rng: ScriptedDiceRng([1, 1, 1, 5, 2, 3]),
    );
    match.roll();
    session.match = match;
    session.surface = AppSurface.play;

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => FarklePage(session: session),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.byKey(const Key('pit-die-0')), findsOneWidget);
    expect(match.canBank, isFalse);
    expect(find.text('ROLL'), findsOneWidget);
    expect(find.text('REST'), findsNothing);
    expect(find.text('◆  ROLL  ◆'), findsNothing);

    await session.toggleDie(4);
    await tester.pump();
    expect(match.dice[4].selected, isTrue);
    expect(find.textContaining("doesn't score"), findsOneWidget);
    expect(find.text('ROLL'), findsOneWidget);

    await session.toggleDie(4);
    await tester.pump();
    expect(match.dice[4].selected, isFalse);
    expect(find.textContaining('Tap dice that score'), findsOneWidget);

    for (final id in [0, 1, 2, 3]) {
      await session.toggleDie(id);
    }
    await tester.pump();
    expect(match.pendingTurnTotal, 1050);
    expect(match.canBank, isTrue);
    expect(find.text('1,050'), findsWidgets);
    expect(find.text('ROLL'), findsOneWidget);
    expect(find.text('REST'), findsOneWidget);
    expect(find.text('◆  ROLL REST  ◆'), findsNothing);

    await tester.tap(find.text('BANK'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(match.players.first.score, 1050);
    expect(match.players.first.onBoard, isTrue);
  });
}
