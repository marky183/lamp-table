import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lamp_table/persist/seat_profile.dart';
import 'package:lamp_table/persist/table_store.dart';
import 'package:lamp_table/session/table_session.dart';
import 'package:lamp_table/ui/friends/friends_page.dart';
import 'package:lamp_table/ui/home/home_room_page.dart';
import 'package:lamp_table/ui/profile/profile_page.dart';
import 'package:lamp_table/ui/title/title_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('empty prefs open on the title, not the table', () async {
    SharedPreferences.setMockInitialValues({});
    final session = TableSession(TableStore());
    await session.hydrate();
    expect(session.surface, AppSurface.title);
    expect(session.profile.isComplete, isFalse);
  });

  test('sit down without a name opens the seat card', () async {
    SharedPreferences.setMockInitialValues({});
    final session = TableSession(TableStore());
    await session.hydrate();
    await session.sitDown();
    expect(session.satDown, isTrue);
    expect(session.surface, AppSurface.profile);
  });

  test('profile persists locally and lets you into the room', () async {
    SharedPreferences.setMockInitialValues({});
    final session = TableSession(TableStore());
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 3),
    );
    expect(session.surface, AppSurface.room);
    expect(session.profile.name, 'Blair');
    expect(session.profile.chipIndex, 3);
  });

  test('saved seat skips the title on the next hydrate', () async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    final session = TableSession(store);
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 5),
    );

    final next = TableSession(store);
    await next.hydrate();
    expect(next.surface, AppSurface.room);
    expect(next.profile.name, 'Blair');
    expect(next.profile.chipIndex, 5);
  });

  testWidgets('SIT DOWN is on the title', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final session = TableSession(TableStore());
    await session.hydrate();
    await tester.pumpWidget(MaterialApp(home: TitlePage(session: session)));
    await tester.pump(const Duration(milliseconds: 2000));
    expect(find.text('LAMP TABLE'), findsOneWidget);
    expect(find.textContaining('First to 10,000'), findsOneWidget);
    expect(find.textContaining('Pick up a game'), findsOneWidget);
    expect(find.byKey(const Key('title-farkle-tray')), findsOneWidget);
    expect(find.byKey(const Key('title-scorecard-pad')), findsOneWidget);
    expect(find.byKey(const Key('title-run-box')), findsOneWidget);
    expect(find.byKey(const Key('title-kids-drawer')), findsOneWidget);
    expect(find.byKey(const Key('sit-down')), findsOneWidget);
    await tester.tap(find.byKey(const Key('sit-down')));
    await tester.pump();
    expect(session.surface, AppSurface.profile);
  });

  testWidgets('title tray and Run box sit you down', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final tray = TableSession(TableStore());
    await tray.hydrate();
    await tester.pumpWidget(MaterialApp(home: TitlePage(session: tray)));
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.tap(find.byKey(const Key('title-farkle-tray')));
    await tester.pump();
    expect(tray.satDown, isTrue);
    expect(tray.surface, AppSurface.profile);

    final box = TableSession(TableStore());
    await box.hydrate();
    await tester.pumpWidget(MaterialApp(home: TitlePage(session: box)));
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.tap(find.byKey(const Key('title-run-box')));
    await tester.pump();
    expect(box.satDown, isTrue);
    expect(box.surface, AppSurface.profile);
  });

  testWidgets('YOU on the rail opens the seat card', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    final session = TableSession(store);
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2),
    );
    expect(session.surface, AppSurface.room);

    await tester.pumpWidget(MaterialApp(home: HomeRoomPage(session: session)));
    await tester.pump();
    expect(find.textContaining('Ivory dice on the tray'), findsOneWidget);
    expect(find.byKey(const Key('room-run-box')), findsOneWidget);
    expect(find.text('Blair · Farkle'), findsOneWidget);
    await tester.tap(find.text('YOU'));
    await tester.pump();
    expect(session.surface, AppSurface.profile);
  });

  testWidgets('FRIENDS on the rail opens the shared-table pad', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    final session = TableSession(store);
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2),
    );

    await tester.pumpWidget(MaterialApp(home: HomeRoomPage(session: session)));
    await tester.pump();
    await tester.tap(find.text('FRIENDS'));
    await tester.pump();
    expect(session.surface, AppSurface.friends);
  });

  testWidgets('MAKE A TABLE then DEAL THIS TABLE opens friend play', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = TableStore();
    final session = TableSession(store)
      ..thinkPause = Duration.zero
      ..tossPause = Duration.zero;
    await session.hydrate();
    await session.sitDown();
    await session.saveProfile(
      const SeatProfile(displayName: 'Blair', chipIndex: 2),
    );
    await session.createFriendTable();
    await tester.pumpWidget(
      MaterialApp(
        home: ListenableBuilder(
          listenable: session,
          builder: (context, _) => FriendsPage(session: session),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('deal-friend-table')), findsOneWidget);
    await tester.tap(find.byKey(const Key('deal-friend-table')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(session.surface, AppSurface.play);
    expect(session.match, isNotNull);
    expect(session.tableTalkEnabled, isTrue);
  });

  testWidgets('take this chair requires a name', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final session = TableSession(TableStore());
    await session.hydrate();
    await session.sitDown();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfilePage(session: session)),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('take-chair')));
    await tester.pump();
    expect(session.surface, AppSurface.profile);
    expect(find.textContaining('Two letters'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('seat-name')), 'Blair');
    await tester.tap(find.byKey(const Key('take-chair')));
    await tester.pump();
    expect(session.surface, AppSurface.room);
    expect(session.profile.name, 'Blair');
  });

  testWidgets('YOUR SEAT asks for a chip as well as a name', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final session = TableSession(TableStore());
    await session.hydrate();
    await session.sitDown();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfilePage(session: session)),
      ),
    );
    await tester.pump();
    expect(find.text('YOUR SEAT'), findsOneWidget);
    expect(find.text('Your name'), findsOneWidget);
    final nameField = tester.widget<TextField>(find.byKey(const Key('seat-name')));
    expect(nameField.style?.color, const Color(0xFF1A1208));
    expect(nameField.style?.fontFamilyFallback, contains('Outfit'));
    expect(nameField.autofocus, isTrue);
    expect(find.text('Chip color'), findsOneWidget);
    expect(find.text('Brass'), findsWidgets);
    await tester.tap(find.bySemanticsLabel('Wine'));
    await tester.pump();
    expect(find.text('Wine'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('seat-name')), 'Jules');
    await tester.tap(find.byKey(const Key('take-chair')));
    await tester.pump();
    expect(session.profile.name, 'Jules');
    expect(session.profile.chipIndex, 3);
  });
}
