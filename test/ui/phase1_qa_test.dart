import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/scorecard/scorecard_page.dart';
import 'package:lamp_table/ui/setup/setup_table_page.dart';
import 'package:lamp_table/ui/shelf/shelf_model.dart';
import 'package:lamp_table/ui/shelf/shelf_setup_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<TableSession> fresh() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    return TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
  }

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('scorecard rail keeps LEAVE, speaker and gear apart at 412 dp', (
    tester,
  ) async {
    phone(tester);
    final session = await fresh();
    await session.saveProfile(
      const SeatProfile(displayName: 'Ada', chipIndex: 2),
    );
    session.setScorecardOnly(true);
    session.setSetupCount(2);
    session.setSeatName(0, 'Ada');
    session.setSeatName(1, 'Alex');
    await session.dealMeIn();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => ScorecardPage(session: session),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('LEAVE'), findsOneWidget);
    final leave = tester.getRect(find.byKey(const Key('leave-table')));
    final speaker = tester.getRect(find.byKey(const Key('sound-toggle')));
    final gear = tester.getRect(find.byKey(const Key('table-settings')));
    expect(leave.right, lessThanOrEqualTo(speaker.left + 0.5));
    expect(speaker.right, lessThanOrEqualTo(gear.left + 0.5));
    expect(leave.overlaps(speaker), isFalse);
    expect(speaker.overlaps(gear), isFalse);
    expect(leave.width, greaterThan(48));
  });

  testWidgets('quick-score chips stay fully labeled on 412 dp', (tester) async {
    phone(tester);
    final session = await fresh();
    session.setScorecardOnly(true);
    session.setSetupCount(2);
    session.setSeatName(0, 'Ada');
    session.setSeatName(1, 'Alex');
    await session.dealMeIn();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => ScorecardPage(session: session),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('1,000'), findsOneWidget);
    expect(find.text('1,500'), findsOneWidget);
    expect(find.text('1,'), findsNothing);
    final thousand = tester.getRect(
      find.byKey(const Key('scorecard-tap-1000')),
    );
    final fifteen = tester.getRect(find.byKey(const Key('scorecard-tap-1500')));
    expect(thousand.left, greaterThanOrEqualTo(0));
    expect(thousand.right, lessThanOrEqualTo(412));
    expect(fifteen.right, lessThanOrEqualTo(412));
    expect(find.text('1,000').hitTestable(), findsOneWidget);
    expect(find.text('1,500').hitTestable(), findsOneWidget);
  });

  test('parked Run does not lock setup names or roster taps', () async {
    final session = await fresh();
    session.setRunTable(true);
    session.setSetupCount(2);
    await session.dealMeIn();
    expect(session.rulesAreLocked, isTrue);

    session.roster.remember('Riley');
    session.setSeatName(0, 'Blair');
    session.setSeatName(1, 'Alex');
    expect(session.draft.seatNames[0], 'Blair');
    expect(session.draft.playerNames[1], 'Alex');

    session.fillNextSeatFromRoster('Riley');
    session.assignRosterToSeat(1, 'Riley');
    expect(session.draft.seatNames[1], 'Riley');

    session.setSetupCount(4);
    expect(session.draft.seatCount, 2);
    session.applyPreset(RulesPreset.kids);
    expect(session.draft.onTheBoard, isNot(HouseRules.kids.onTheBoard));
  });

  testWidgets('setup names stay editable while a Run is parked', (
    tester,
  ) async {
    phone(tester);
    final session = await fresh();
    session.setRunTable(true);
    session.setSetupCount(2);
    await session.dealMeIn();
    session.surface = AppSurface.setup;
    session.setupStep = SetupStep.names;
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => SetupTablePage(session: session),
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(find.byKey(const Key('setup-name-p1')), 'Jordan');
    await tester.pump();
    expect(session.draft.playerNames[1], 'Jordan');
  });

  testWidgets('shelf setup sheet names Farkle, Run and Go Fish seats', (
    tester,
  ) async {
    phone(tester);
    final session = await fresh();
    await session.saveProfile(
      const SeatProfile(displayName: 'Ada', chipIndex: 2),
    );

    Future<void> open(ShelfEntry game) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return TextButton(
                  onPressed: () => showShelfSetup(context, session, game),
                  child: const Text('open'),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    await open(farkleEntry);
    expect(find.byKey(const Key('shelf-name-0')), findsOneWidget);
    expect(
      find.byKey(const Key('shelf-mood-bar'), skipOffstage: false),
      findsOneWidget,
    );
    expect(find.text('AI MOOD', skipOffstage: false), findsOneWidget);
    await tester.enterText(find.byKey(const Key('shelf-name-0')), 'Blair');
    await tester.tap(find.byKey(const Key('shelf-setup-close')));
    await tester.pumpAndSettle();

    await open(runEntry);
    expect(find.byKey(const Key('shelf-name-0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('shelf-setup-close')));
    await tester.pumpAndSettle();

    await open(goFishEntry);
    expect(find.byKey(const Key('shelf-name-0')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('shelf-name-0')), 'Casey');
    await tester.tap(find.byKey(const Key('shelf-seat-1')));
    await tester.pump();
    expect(find.byKey(const Key('shelf-name-1')), findsOneWidget);
  });
}
