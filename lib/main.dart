import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'persist/table_store.dart';
import 'session/table_session.dart';
import 'theme/looks.dart';
import 'theme/palette.dart';
import 'transport/connectivity_status.dart';
import 'ui/friends/friends_page.dart';
import 'ui/hall/hall_page.dart';
import 'ui/profile/profile_page.dart';
import 'ui/rules/house_rules_page.dart';
import 'ui/setup/setup_table_page.dart';
import 'ui/shell/play_surface.dart';
import 'ui/shelf/scaled_shelf_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await Looks.preload();
  final network = ConnectivityNetworkStatus();
  await network.start();
  final store = TableStore();
  final session = TableSession(store, network: network);
  try {
    await session.hydrate();
  } catch (error, stack) {
    debugPrint('hydrate failed; opening a fresh table: $error\n$stack');
  }
  runApp(LampTableApp(session: session));
}

class LampTableApp extends StatelessWidget {
  const LampTableApp({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lamp Table',
      debugShowCheckedModeBanner: false,
      theme: LampPalette.theme().copyWith(
        scaffoldBackgroundColor: const Color(0xFF120A06),
      ),
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: Scaffold(
              resizeToAvoidBottomInset: true,
              body: switch (session.surface) {
                AppSurface.title => ScaledShelfPage(session: session),
                AppSurface.profile => ProfilePage(session: session),
                AppSurface.room => ScaledShelfPage(session: session),
                AppSurface.setup => SetupTablePage(session: session),
                AppSurface.rules => HouseRulesPage(session: session),
                AppSurface.play => PlaySurface(session: session),
                AppSurface.friends => FriendsPage(session: session),
                AppSurface.hall => HallPage(session: session),
              },
            ),
          );
        },
      ),
    );
  }
}
