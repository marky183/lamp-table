import 'package:flutter/material.dart';

import '../../engine/match.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../widgets/coming_slip.dart';
import '../widgets/physics_dice.dart';
import '../widgets/plaques.dart';
import '../widgets/table_stage.dart';

/// First launch: walk to the table and pick a game off the shelf.
class TitlePage extends StatefulWidget {
  const TitlePage({super.key, required this.session});

  final TableSession session;

  @override
  State<TitlePage> createState() => _TitlePageState();
}

class _TitlePageState extends State<TitlePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _lamp;

  static final _shelfDice = List.generate(
    6,
    (i) => TableDie(id: i, face: const [5, 3, 6, 2, 4, 1][i]),
  );

  @override
  void initState() {
    super.initState();
    _lamp = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..forward();
  }

  @override
  void dispose() {
    _lamp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final landscape = size.width > size.height;
    final phone = !landscape && size.shortestSide < 600;

    return AnimatedBuilder(
      animation: _lamp,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_lamp.value);
        return RoomAtmosphere(
          landscape: landscape,
          dim: false,
          sceneAsset: landscape
              ? 'assets/scenes/room_landscape.jpg'
              : 'assets/scenes/room_portrait.jpg',
          child: Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                child: ColoredBox(
                  color: const Color(0xFF050302)
                      .withValues(alpha: (1 - t) * 0.88),
                ),
              ),
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: landscape
                          ? const Alignment(-0.72, -0.2)
                          : const Alignment(-0.62, -0.28),
                      radius: 0.28 + t * 0.78,
                      colors: [
                        NightPalette.glow.withValues(alpha: 0.10 + t * 0.42),
                        NightPalette.glow.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: size.height * 0.08,
                width: landscape ? size.width * 0.42 : size.width * 0.55,
                height: landscape ? size.height * 0.55 : size.height * 0.42,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: widget.session.cycleAlbum,
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    landscape ? 28 : 14,
                    landscape ? 10 : 16,
                    landscape ? 28 : 14,
                    phone ? 12 : 16,
                  ),
                  child: Column(
                    children: [
                      Opacity(
                        opacity: t.clamp(0, 1),
                        child: Column(
                          children: [
                            Text(
                              'LAMP TABLE',
                              textAlign: TextAlign.center,
                              style: NightPalette.goldEngraved(
                                size: landscape ? 36 : 28,
                                letterSpacing: 5.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '◆',
                              style: TextStyle(
                                color: NightPalette.brass.withValues(
                                  alpha: 0.55 + t * 0.35,
                                ),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 6),
                            FeltSlip(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              child: Text(
                                'The lamp is on. First to 10,000 wins.',
                                textAlign: TextAlign.center,
                                style: NightPalette.ivoryOnWalnut(
                                  size: 14,
                                  letterSpacing: 0.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Flexible(
                        flex: 8,
                        child: Opacity(
                          opacity: t < 0.32
                              ? 0
                              : ((t - 0.32) / 0.68).clamp(0, 1),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Pick up a game from the shelf',
                                  textAlign: TextAlign.center,
                                  style: NightPalette.ivoryOnWalnut(
                                    size: phone ? 14 : 13,
                                    letterSpacing: 0.45,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _Shelf(
                                  landscape: landscape,
                                  phone: phone,
                                  dice: _shelfDice,
                                  onTray: widget.session.sitDown,
                                  onPad: () => widget.session.sitDown(
                                    scorecardPad: true,
                                  ),
                                  onBox: () =>
                                      widget.session.sitDown(runBox: true),
                                ),
                                SizedBox(height: phone ? 12 : 10),
                                WalnutToken(
                                  key: const Key('sit-down'),
                                  label: 'SIT\nDOWN',
                                  size: landscape ? 88 : (phone ? 104 : 108),
                                  onTap: widget.session.sitDown,
                                ),
                                const SizedBox(height: 8),
                                WayfindPlaque(
                                  key: const Key('title-hall'),
                                  label: 'HALL',
                                  mark: RailMark.hall,
                                  onTap: widget.session.openHall,
                                ),
                                const SizedBox(height: 8),
                                KidsDrawer(
                                  key: const Key('title-kids-drawer'),
                                  compact: false,
                                  onTap: (id) {
                                    if (id == 'go-fish') {
                                      widget.session.sitDown(goFish: true);
                                    } else {
                                      widget.session.teaseKids(id);
                                    }
                                  },
                                ),
                                const SizedBox(height: 8),
                                FeltSlip(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 7,
                                  ),
                                  child: Text(
                                    'Lift the tray, the pad, or the box. Sit down to take your chair.',
                                    textAlign: TextAlign.center,
                                    style: NightPalette.ivoryOnWalnut(
                                      size: 13,
                                      letterSpacing: 0.25,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: ListenableBuilder(
                  listenable: widget.session,
                  builder: (context, _) {
                    final stub = widget.session.stubSheet;
                    if (stub == null || !stub.startsWith('kids')) {
                      return const IgnorePointer(child: SizedBox.expand());
                    }
                    return ComingSlip.kids(
                      stubId: stub,
                      onClose: widget.session.hideStub,
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Shelf extends StatelessWidget {
  const _Shelf({
    required this.landscape,
    required this.phone,
    required this.dice,
    required this.onTray,
    required this.onPad,
    required this.onBox,
  });

  final bool landscape;
  final bool phone;
  final List<TableDie> dice;
  final VoidCallback onTray;
  final VoidCallback onPad;
  final VoidCallback onBox;

  @override
  Widget build(BuildContext context) {
    final traySize = landscape ? 156.0 : (phone ? 148.0 : 164.0);
    final padW = landscape ? 100.0 : (phone ? 88.0 : 96.0);
    final padH = landscape ? 118.0 : (phone ? 110.0 : 116.0);
    final boxW = landscape ? 118.0 : (phone ? 108.0 : 116.0);
    final boxH = landscape ? 98.0 : (phone ? 90.0 : 96.0);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: ShelfPlank(
        child: Padding(
          padding: EdgeInsets.fromLTRB(phone ? 8 : 14, 18, phone ? 8 : 14, 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  WalnutTrayRing(
                    key: const Key('title-farkle-tray'),
                    diameter: traySize,
                    onTap: onTray,
                    child: PhysicsDicePit(
                      dice: dice,
                      inFlight: false,
                      epoch: 0,
                      enabled: false,
                      onTapDie: (_) => onTray(),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Farkle · ivory dice',
                    style: NightPalette.ivoryOnWalnut(
                      size: 12,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
              SizedBox(width: landscape ? 14 : 6),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ScorecardPad(
                    key: const Key('title-scorecard-pad'),
                    width: padW,
                    height: padH,
                    onTap: onPad,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Scorecard · pencil pad',
                    style: NightPalette.ivoryOnWalnut(
                      size: 12,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
              SizedBox(width: landscape ? 14 : 6),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RunBoardBox(
                    key: const Key('title-run-box'),
                    width: boxW,
                    height: boxH,
                    onTap: onBox,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Run · chips in the box',
                    style: NightPalette.ivoryOnWalnut(
                      size: 12,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
