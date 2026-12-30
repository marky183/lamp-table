import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/house_rules.dart';
import 'package:lamp_table/engine/match.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/farkle/farkle_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('New game confirm keeps, restarts, and returns to setup', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    session.match = FarkleMatch.newGame(HouseRules.official)..roll();
    session.surface = AppSurface.play;
    session.foreground = 'farkle';

    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => FarklePage(session: session),
        ),
      ),
    );
    await tester.pump();

    final neu = tester.getRect(find.byKey(const Key('new-game')));
    expect(neu.height, greaterThanOrEqualTo(44));
    expect(neu.width, greaterThanOrEqualTo(44));
    final leave = tester.getRect(find.byKey(const Key('leave-table')));
    expect(neu.overlaps(leave), isFalse);

    await tester.tap(find.byKey(const Key('new-game')));
    await tester.pump();
    expect(find.byKey(const Key('new-game-confirm')), findsOneWidget);
    expect(find.text('Restart, same players and rules'), findsOneWidget);
    expect(find.text('Back to setup'), findsOneWidget);
    expect(find.text('Keep playing'), findsOneWidget);

    await tester.tap(find.byKey(const Key('keep-playing')));
    await tester.pump();
    expect(session.newGameConfirm, isFalse);
    expect(session.match, isNotNull);
    expect(session.match!.rulesLocked, isTrue);

    await tester.tap(find.byKey(const Key('new-game')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('restart-same')));
    await tester.pump();
    expect(session.match!.rulesLocked, isFalse);
    expect(session.surface, AppSurface.play);

    session.match!.roll();
    await tester.pump();
    await tester.tap(find.byKey(const Key('new-game')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('back-to-setup')));
    await tester.pump();
    expect(session.match, isNull);
    expect(session.surface, AppSurface.setup);
  });
}
