import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/engine/go_fish.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/home/home_room_page.dart';
import 'package:lamp_table/ui/shell/play_surface.dart';
import 'package:lamp_table/ui/title/title_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void phoneView(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<TableSession> seated() async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    await store.init();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2),
    );
    return session;
  }

  testWidgets('kids Go Fish opens a real table, not a Coming slip', (
    tester,
  ) async {
    phoneView(tester);
    final session = await seated();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            return switch (session.surface) {
              AppSurface.play => PlaySurface(session: session),
              _ => HomeRoomPage(session: session),
            };
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('room-kids-drawer')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('kids-box-go-fish')));
    await tester.tap(find.byKey(const Key('kids-box-go-fish')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('kids-coming-slip')), findsNothing);
    expect(find.byKey(const Key('fish-table')), findsOneWidget);
    expect(find.byKey(const Key('fish-hand')), findsOneWidget);
    expect(find.byKey(const Key('fish-pond')), findsOneWidget);
    expect(session.fish, isNotNull);
    expect(session.fish!.seatCount, 2);
    expect(find.textContaining('Sequence'), findsNothing);
    expect(find.textContaining('Poker'), findsNothing);
  });

  testWidgets('landscape KIDS rail opens the pond', (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = await seated();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            return switch (session.surface) {
              AppSurface.play => PlaySurface(session: session),
              _ => HomeRoomPage(session: session),
            };
          },
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('room-kids-rail')), findsOneWidget);
    await tester.tap(find.byKey(const Key('room-kids-rail')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('kids-coming-slip')), findsNothing);
    expect(find.byKey(const Key('fish-table')), findsOneWidget);
  });

  testWidgets('Old Maid stays a tease', (tester) async {
    phoneView(tester);
    final session = await seated();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => HomeRoomPage(session: session),
        ),
      ),
    );
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('kids-box-old-maid')));
    await tester.tap(find.byKey(const Key('kids-box-old-maid')));
    await tester.pump();
    expect(find.byKey(const Key('kids-coming-slip')), findsOneWidget);
    expect(find.text('Coming to this shelf'), findsOneWidget);
    expect(session.surface, isNot(AppSurface.play));
    expect(session.fish, isNull);
  });

  testWidgets('ask then Hand to the next seat', (tester) async {
    phoneView(tester);
    final session = await seated();
    session.surface = AppSurface.play;
    session.fish = FishMatch.testDeal(
      names: const ['Blair', 'Alex'],
      hands: [
        [const FishCard(1, 0), const FishCard(2, 0)],
        [const FishCard(3, 0)],
      ],
      stock: const [FishCard(4, 0)],
    );
    session.fishCoachSeen = true;
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => PlaySurface(session: session),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('fish-table')), findsOneWidget);
    await tester.tap(find.byKey(const Key('fish-card-AC')));
    await tester.pump();
    expect(find.byKey(const Key('fish-ask-1')), findsOneWidget);
    await tester.tap(find.byKey(const Key('fish-chair-1')));
    await tester.pump();
    expect(session.fish!.phase, FishPhase.handingOff);
    expect(find.byKey(const Key('fish-handoff')), findsOneWidget);
    expect(find.textContaining('Sequence'), findsNothing);
    await tester.tap(find.byKey(const Key('handoff-bar')));
    await tester.pump();
    expect(session.fish!.actor, 1);
    expect(session.fish!.phase, FishPhase.asking);
  });

  testWidgets('title Go Fish sits you down instead of teasing', (tester) async {
    phoneView(tester);
    SharedPreferences.setMockInitialValues({});
    final session = TableSession(TableStore());
    await session.hydrate();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => TitlePage(session: session),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.ensureVisible(find.byKey(const Key('kids-box-go-fish')));
    await tester.tap(find.byKey(const Key('kids-box-go-fish')));
    await tester.pump();
    expect(find.byKey(const Key('kids-coming-slip')), findsNothing);
    expect(session.satDown, isTrue);
    expect(session.surface, AppSurface.profile);
  });
}
