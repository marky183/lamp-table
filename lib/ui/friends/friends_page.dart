import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../net/friend_table.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../widgets/plaques.dart';
import '../widgets/table_stage.dart';

/// Create or join a shared Farkle table. Same engine as solo; the transport
/// carries JSON. On this phone, the other chair is a second local seat so
/// morning tests can walk both sides without Firebase.
class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key, required this.session});

  final TableSession session;

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final table = session.friendTable;
    final lineUp = session.line.up;
    final landscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    return RoomAtmosphere(
      landscape: landscape,
      dim: false,
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
                child: CreamCard(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: WayfindPlaque(
                            key: const Key('back-table'),
                            label: 'BACK',
                            mark: RailMark.back,
                            onTap: session.goBack,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'THE OTHER CHAIRS',
                          style: NightPalette.serif(
                            size: 24,
                            letterSpacing: 2.8,
                          ),
                        ),
                        Text(
                          '◆',
                          style: TextStyle(
                            color: NightPalette.brass.withValues(alpha: 0.85),
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          lineUp
                              ? 'A code opens a shared Farkle pad. Solo and pass-and-play stay on this phone.'
                              : 'The line is down. Solo and pass-and-play still deal at this table.',
                          textAlign: TextAlign.center,
                          style: NightPalette.serif(
                            size: 13,
                            style: FontStyle.italic,
                            weight: FontWeight.w400,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            GoldPill(
                              label: 'On the line',
                              selected: lineUp,
                              onTap: lineUp
                                  ? null
                                  : () => session.setLineUp(true),
                            ),
                            GoldPill(
                              key: const Key('airplane'),
                              label: 'Airplane',
                              selected: !lineUp,
                              onTap: lineUp
                                  ? () => session.setLineUp(false)
                                  : null,
                            ),
                          ],
                        ),
                        if (session.notice != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            session.notice!,
                            textAlign: TextAlign.center,
                            style: NightPalette.serif(
                              size: 14,
                              color: const Color(0xFF8A3A28),
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        if (table == null) ...[
                          WalnutToken(
                            key: const Key('create-table'),
                            label: 'MAKE A\nTABLE',
                            onTap: session.createFriendTable,
                            size: 108,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Or sit with a code',
                            style: NightPalette.inkOnCream(
                              size: 13,
                              letterSpacing: 0.4,
                            ),
                          ),
                          TextField(
                            key: const Key('join-code'),
                            controller: _code,
                            textAlign: TextAlign.center,
                            textCapitalization: TextCapitalization.characters,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(4),
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[A-Za-z0-9]'),
                              ),
                            ],
                            style: NightPalette.serif(
                              size: 28,
                              letterSpacing: 8,
                              weight: FontWeight.w700,
                            ),
                            cursorColor: NightPalette.brass,
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: 'K7M2',
                              border: InputBorder.none,
                              enabledBorder: UnderlineInputBorder(
                                borderSide: BorderSide(
                                  color: Color(0x66C9A24A),
                                ),
                              ),
                              focusedBorder: UnderlineInputBorder(
                                borderSide: BorderSide(
                                  color: Color(0xFFC9A24A),
                                  width: 1.4,
                                ),
                              ),
                            ),
                            onSubmitted: session.joinFriendTable,
                          ),
                          const SizedBox(height: 12),
                          GoldPill(
                            key: const Key('join-table'),
                            label: 'Sit with that code',
                            selected: true,
                            onTap: () => session.joinFriendTable(_code.text),
                          ),
                        ] else ...[
                          Text(
                            table.code,
                            key: const Key('table-code'),
                            style: NightPalette.serif(
                              size: 40,
                              letterSpacing: 8,
                              weight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            session.localChair == LocalChair.host
                                ? 'You are the host chair.'
                                : 'You are the guest chair.',
                            style: NightPalette.serif(
                              size: 14,
                              style: FontStyle.italic,
                              weight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _SeatLine(
                            label: 'Chair one',
                            name: table.host.displayName,
                            empty: false,
                          ),
                          _SeatLine(
                            label: 'Chair two',
                            name: table.guest?.displayName ?? 'Empty',
                            empty: table.guestEmpty,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Dice go on the felt from here. TALK waits on that pad.',
                            textAlign: TextAlign.center,
                            style: NightPalette.serif(
                              size: 13,
                              style: FontStyle.italic,
                              weight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 14),
                          if (session.match != null && !session.match!.isOver)
                            WalnutToken(
                              key: const Key('open-friend-table'),
                              label: 'OPEN THE\nTABLE',
                              onTap: session.resumeMatch,
                              size: 108,
                            )
                          else
                            WalnutToken(
                              key: const Key('deal-friend-table'),
                              label: 'DEAL THIS\nTABLE',
                              onTap: session.dealMeIn,
                              size: 108,
                            ),
                          const SizedBox(height: 12),
                          GoldPill(
                            key: const Key('sit-other-chair'),
                            label: session.localChair == LocalChair.host
                                ? 'Sit as the other chair'
                                : 'Back to the host chair',
                            selected: true,
                            onTap: session.sitAsOtherChair,
                          ),
                          const SizedBox(height: 10),
                          GoldPill(
                            label: 'Leave this code',
                            selected: false,
                            onTap: session.leaveFriendTable,
                          ),
                        ],
                        const SizedBox(height: 22),
                        WalnutToken(
                          label: 'BACK TO\nTHE ROOM',
                          onTap: session.backToRoom,
                          size: 96,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeatLine extends StatelessWidget {
  const _SeatLine({
    required this.label,
    required this.name,
    required this.empty,
  });

  final String label;
  final String name;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: NightPalette.serif(size: 14))),
          Text(
            empty ? 'Empty chair' : name,
            style: NightPalette.serif(
              size: 15,
              weight: FontWeight.w700,
              color: empty ? const Color(0xFF8A6A28) : NightPalette.ink,
            ),
          ),
        ],
      ),
    );
  }
}
