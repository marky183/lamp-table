import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/run_board.dart';
import 'package:lamp_table/engine/run_card.dart';
import 'package:lamp_table/engine/run_match.dart';
import 'package:lamp_table/engine/run_rules.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/shell/play_surface.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void phoneView(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<TableSession> seatedRun(RunMatch match) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero
      ..runCoachSeen = true
      ..run = match
      ..surface = AppSurface.play;
    return session;
  }

  Future<void> mount(WidgetTester tester, TableSession session) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => PlaySurface(session: session),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('number card lights only the empty matching square', (
    tester,
  ) async {
    phoneView(tester);
    final card = OfficialBoard.at(1, 1).card!;
    final twins = OfficialBoard.squaresFor(card);
    final occ = List<int?>.filled(100, null);
    occ[twins.first.index] = 1;
    final session = await seatedRun(
      RunMatch.scripted(
        rules: RunRules.official2,
        players: [
          RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: [card]),
          RunPlayer(id: 'p1', name: 'Alex', teamId: 1),
        ],
        occupancy: occ,
        deck: [const RunCard(RunSuit.diamonds, RunRank.three)],
      ),
    );
    await mount(tester, session);
    expect(find.byKey(Key('run-legal-${twins.last.row}-${twins.last.col}')), findsNothing);

    await tester.tap(find.byKey(Key('run-card-${card.code}-0')));
    await tester.pump();
    expect(find.byKey(Key('run-legal-${twins.last.row}-${twins.last.col}')), findsOneWidget);
    expect(find.byKey(Key('run-legal-${twins.first.row}-${twins.first.col}')), findsNothing);
    expect(find.byKey(const Key('run-legal-0-0')), findsNothing);
    expect(find.textContaining('Sequence'), findsNothing);

    await tester.tap(find.byKey(Key('run-card-${card.code}-0')));
    await tester.pump();
    expect(find.byKey(Key('run-legal-${twins.last.row}-${twins.last.col}')), findsNothing);
  });

  testWidgets('one-eyed jack lights only a legal lift', (tester) async {
    phoneView(tester);
    final occ = List<int?>.filled(100, null);
    final locked = List<bool>.filled(100, false);
    occ[const BoardCoord(1, 1).index] = 1;
    occ[const BoardCoord(2, 2).index] = 1;
    occ[const BoardCoord(3, 3).index] = 0;
    locked[const BoardCoord(1, 1).index] = true;
    const jack = RunCard(RunSuit.hearts, RunRank.jack);
    final session = await seatedRun(
      RunMatch.scripted(
        rules: RunRules.official2,
        players: [
          RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: [jack]),
          RunPlayer(id: 'p1', name: 'Alex', teamId: 1),
        ],
        occupancy: occ,
        locked: locked,
        deck: [const RunCard(RunSuit.diamonds, RunRank.three)],
      ),
    );
    await mount(tester, session);
    await tester.tap(find.byKey(const Key('run-card-JH-0')));
    await tester.pump();
    expect(find.byKey(const Key('run-legal-2-2')), findsOneWidget);
    expect(find.byKey(const Key('run-legal-1-1')), findsNothing);
    expect(find.byKey(const Key('run-legal-3-3')), findsNothing);
  });

  testWidgets('dead card does not false-glow its covered pictures', (
    tester,
  ) async {
    phoneView(tester);
    const two = RunCard(RunSuit.clubs, RunRank.two);
    final occ = List<int?>.filled(100, null);
    for (final at in OfficialBoard.squaresFor(two)) {
      occ[at.index] = 1;
    }
    final session = await seatedRun(
      RunMatch.scripted(
        rules: RunRules.official2,
        players: [
          RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: [two]),
          RunPlayer(id: 'p1', name: 'Alex', teamId: 1),
        ],
        occupancy: occ,
        deck: [const RunCard(RunSuit.diamonds, RunRank.ace)],
      ),
    );
    await mount(tester, session);
    await tester.tap(find.byKey(const Key('run-card-2C-0')));
    await tester.pump();
    expect(find.byKey(const Key('run-exchange')), findsOneWidget);
    for (final at in OfficialBoard.squaresFor(two)) {
      expect(find.byKey(Key('run-legal-${at.row}-${at.col}')), findsNothing);
    }
  });

  testWidgets('two-eyed jack does not light free corners or chips', (
    tester,
  ) async {
    phoneView(tester);
    final occ = List<int?>.filled(100, null);
    occ[const BoardCoord(1, 1).index] = 1;
    const jack = RunCard(RunSuit.clubs, RunRank.jack);
    final session = await seatedRun(
      RunMatch.scripted(
        rules: RunRules.official2,
        players: [
          RunPlayer(id: 'p0', name: 'You', teamId: 0, hand: [jack]),
          RunPlayer(id: 'p1', name: 'Alex', teamId: 1),
        ],
        occupancy: occ,
        deck: [const RunCard(RunSuit.diamonds, RunRank.three)],
      ),
    );
    await mount(tester, session);
    await tester.tap(find.byKey(const Key('run-card-JC-0')));
    await tester.pump();
    expect(find.byKey(const Key('run-legal-1-2')), findsOneWidget);
    expect(find.byKey(const Key('run-legal-1-1')), findsNothing);
    expect(find.byKey(const Key('run-legal-0-0')), findsNothing);
    expect(find.textContaining('Sequence'), findsNothing);
  });
}
