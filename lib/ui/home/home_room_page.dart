import 'package:flutter/material.dart';

import '../../engine/match.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../coach/sit_down_coach.dart';
import '../help/help_sheet.dart';
import '../widgets/coming_slip.dart';
import '../widgets/physics_dice.dart';
import '../widgets/plaques.dart';
import '../widgets/table_stage.dart';

class HomeRoomPage extends StatelessWidget {
  const HomeRoomPage({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height;
    final tablet = size.shortestSide >= 600;
    final farkleLive = session.match != null && !session.match!.isOver;
    final inProgress =
        farkleLive ||
        (session.run != null && !session.run!.isOver) ||
        (session.scorecard != null && !session.scorecard!.isOver);
    final dice = farkleLive
        ? session.match!.dice
        : List.generate(
            6,
            (i) => TableDie(id: i, face: const [5, 3, 6, 2, 4, 1][i]),
          );

    return RoomAtmosphere(
      landscape: landscape,
      dim: session.lampDim,
      child: Stack(
        children: [
          // Photograph already has the console and lamp. Tap the left glow.
          Positioned(
            left: 0,
            top: size.height * (landscape ? 0.06 : 0.04),
            width: landscape ? size.width * 0.38 : size.width * 0.48,
            height: landscape ? size.height * 0.42 : size.height * 0.22,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: session.toggleNeedle,
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                landscape ? 18 : 10,
                8,
                landscape ? 18 : 10,
                MediaQuery.paddingOf(context).bottom.clamp(10.0, 48.0) + 6,
              ),
              child: Column(
                children: [
                  if (landscape)
                    const Expanded(flex: 28, child: SizedBox.expand()),
                  if (!landscape)
                    Padding(
                      padding: const EdgeInsets.only(
                        left: 8,
                        bottom: 8,
                        top: 4,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FeltSlip(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Text(
                            inProgress
                                ? 'A night is open — lift it from the table'
                                : 'Pick up the tray, the pad, or the board box',
                            style: NightPalette.ivoryOnWalnut(
                              size: 12,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    flex: landscape ? 72 : 1,
                    child: TableStage(
                      round: true,
                      topHeavy: !landscape,
                      emboss: true,
                      plaques: [
                        RailPlaque(
                          label: 'FRIENDS',
                          mark: RailMark.friends,
                          onTap: session.openFriends,
                        ),
                        RailPlaque(
                          label: 'YOU',
                          mark: RailMark.you,
                          onTap: session.openProfile,
                        ),
                        RailPlaque(
                          key: const Key('help-rail'),
                          label: 'HELP',
                          mark: RailMark.help,
                          onTap: session.openHelp,
                        ),
                        RailPlaque(
                          key: const Key('room-run'),
                          label: 'RUN',
                          mark: RailMark.unlock,
                          onTap: session.openRunSetup,
                        ),
                        if (landscape || tablet)
                          RailPlaque(
                            key: const Key('room-kids-rail'),
                            label: 'KIDS',
                            mark: RailMark.kids,
                            onTap: () => session.openGoFish(),
                          ),
                      ],
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FeltSlip(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  5,
                                  12,
                                  6,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (session.friendTable != null)
                                      Text(
                                        'Table ${session.friendTable!.code}',
                                        style: NightPalette.ivoryOnWalnut(
                                          size: 11,
                                          letterSpacing: 0.6,
                                        ),
                                      )
                                    else if (session.profile.isComplete)
                                      Text(
                                        '${session.profile.name} · Farkle',
                                        style: NightPalette.ivoryOnWalnut(
                                          size: 11,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                    Text(
                                      farkleLive
                                          ? 'Farkle is mid-night. Lift the tray to sit back.'
                                          : (session.run != null &&
                                                !session.run!.isOver)
                                          ? 'A board is open. Lift the box to sit back.'
                                          : (session.scorecard != null &&
                                                !session.scorecard!.isOver)
                                          ? 'The scorecard is open. Lift the pad to sit back.'
                                          : 'Ivory dice on the tray. A pencil on the pad. Chips in the box. Nothing dealt yet.',
                                      textAlign: TextAlign.center,
                                      style: NightPalette.ivoryOnWalnut(
                                        size: 12,
                                        letterSpacing: 0.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              ShelfPlank(
                                child: Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    landscape ? 16 : 8,
                                    16,
                                    landscape ? 16 : 8,
                                    12,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          WalnutTrayRing(
                                            key: const Key('house-tray'),
                                            diameter: landscape ? 188 : 168,
                                            onTap: session.pickUpTray,
                                            child: PhysicsDicePit(
                                              dice: dice,
                                              inFlight: false,
                                              epoch: 0,
                                              enabled: false,
                                              onTapDie: (_) =>
                                                  session.pickUpTray(),
                                            ),
                                          ),
                                          Text(
                                            farkleLive
                                                ? 'Lift to sit back'
                                                : 'Farkle · ivory dice',
                                            style: NightPalette.ivoryOnWalnut(
                                              size: 11,
                                              letterSpacing: 0.35,
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(width: landscape ? 12 : 4),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          ScorecardPad(
                                            key: const Key(
                                              'room-scorecard-pad',
                                            ),
                                            width: landscape ? 104 : 90,
                                            height: landscape ? 122 : 110,
                                            onTap: session.openScorecardSetup,
                                          ),
                                          Text(
                                            session.scorecard != null &&
                                                    !session.scorecard!.isOver
                                                ? 'Lift to sit back'
                                                : 'Scorecard · pencil pad',
                                            style: NightPalette.ivoryOnWalnut(
                                              size: 11,
                                              letterSpacing: 0.35,
                                            ),
                                          ),
                                        ],
                                      ),
                                      SizedBox(width: landscape ? 12 : 4),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          RunBoardBox(
                                            key: const Key('room-run-box'),
                                            width: landscape ? 120 : 108,
                                            height: landscape ? 100 : 90,
                                            onTap: session.openRunSetup,
                                          ),
                                          Text(
                                            session.run != null &&
                                                    !session.run!.isOver
                                                ? 'Night open'
                                                : 'Run · chips in the box',
                                            style: NightPalette.ivoryOnWalnut(
                                              size: 11,
                                              letterSpacing: 0.35,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              KidsDrawer(
                                key: const Key('room-kids-drawer'),
                                compact: !landscape,
                                onTap: (id) {
                                  if (id == 'go-fish') {
                                    session.openGoFish();
                                  } else {
                                    session.teaseKids(id);
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 8,
            top: MediaQuery.paddingOf(context).top + 8,
            child: WayfindPlaque(
              key: const Key('room-hall'),
              label: 'HALL',
              mark: RailMark.hall,
              onTap: session.openHall,
            ),
          ),
          Positioned(
            left: 8,
            top: MediaQuery.paddingOf(context).top + 8,
            child: GestureDetector(
              onTap: session.toggleLamp,
              child: const SizedBox(width: 72, height: 120),
            ),
          ),
          if (session.stubSheet != null &&
              session.stubSheet!.startsWith('kids'))
            ComingSlip.kids(
              stubId: session.stubSheet!,
              onClose: session.hideStub,
            )
          else if (session.stubSheet != null)
            _Note(
              id: session.stubSheet!,
              onClose: session.hideStub,
              friendsCopy: session.friendsSheetCopy,
            ),
          if (session.helpOpen) HelpSheet(session: session),
          if (session.coachVisible)
            Positioned(
              left: 16,
              right: 16,
              bottom: MediaQuery.paddingOf(context).bottom + 72,
              child: SitDownCoach(session: session),
            ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.id, required this.onClose, this.friendsCopy});

  final String id;
  final VoidCallback onClose;
  final (String, String)? friendsCopy;

  @override
  Widget build(BuildContext context) {
    final copy = switch (id) {
      'friends' =>
        friendsCopy ??
            (
              'The other chairs',
              'You vs Lamp and pass-and-play work on this phone. Friend async uses the same engine when you have a connection.',
            ),
      'you' => (
        'Your seat',
        'Open YOU on the rail to change the name and chip. Nothing leaves this phone.',
      ),
      'unlock' => (
        'The cabinet',
        '31 and gin stay in the drawer. Run sits on the tray next to dice.',
      ),
      'kids' => (
        'Kids shelf',
        'A box on the table, not a cartoon reskin. Go Fish waits until the grown-up games sit right.',
      ),
      'friends-coming' => (
        'Friends coming',
        'Invite codes for a distant chair sit here later. Pass-and-play and the scorecard work on this phone tonight.',
      ),
      _ => ('Still in the drawer', 'That part of the room is not built yet.'),
    };

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onClose,
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.45),
        child: Center(
          child: GestureDetector(
            onTap: () {},
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: CreamCard(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(copy.$1, style: NightPalette.serif(size: 26)),
                    const SizedBox(height: 8),
                    Text(
                      copy.$2,
                      style: NightPalette.serif(
                        size: 15,
                        weight: FontWeight.w400,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    GoldPill(
                      label: 'Back to the room',
                      selected: true,
                      onTap: onClose,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
