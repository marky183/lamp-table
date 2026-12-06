import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../engine/score_copy.dart';
import '../../persist/seat_profile.dart';
import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../widgets/plaques.dart';
import '../widgets/table_stage.dart';

/// Local name and chip. Required once; editable from YOU on the rail.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.session});

  final TableSession session;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final TextEditingController _name;
  late int _chip;
  String? _error;

  bool get _firstTime => widget.session.seatingGuest
      ? !widget.session.guestProfile.isComplete
      : !widget.session.profile.isComplete;

  @override
  void initState() {
    super.initState();
    final p = widget.session.seatingGuest
        ? widget.session.guestProfile
        : widget.session.profile;
    _name = TextEditingController(text: p.displayName);
    _chip = p.chipIndex;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final src = widget.session.seatingGuest
        ? widget.session.guestProfile
        : widget.session.profile;
    final next = SeatProfile(
      displayName: _name.text.trim(),
      chipIndex: _chip,
      seatId: src.seatId,
    );
    if (!next.isComplete) {
      setState(() => _error = 'Two letters at least. That’s your chair.');
      return;
    }
    await widget.session.saveProfile(next);
  }

  @override
  Widget build(BuildContext context) {
    final landscape =
        MediaQuery.sizeOf(context).width > MediaQuery.sizeOf(context).height;

    final keyboard = MediaQuery.viewInsetsOf(context).bottom;

    return RoomAtmosphere(
      landscape: landscape,
      dim: false,
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: keyboard),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 16),
                  child: CreamCard(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!_firstTime || widget.session.seatingGuest)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: WayfindPlaque(
                                key: const Key('back-table'),
                                label: 'BACK',
                                mark: RailMark.back,
                                onTap: widget.session.goBack,
                              ),
                            ),
                          if (!_firstTime || widget.session.seatingGuest)
                            const SizedBox(height: 12),
                          Text(
                            'YOUR SEAT',
                            style: NightPalette.serif(
                              size: 24,
                              letterSpacing: 3.2,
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
                            widget.session.seatingGuest
                                ? 'The other chair on this table. Still local.'
                                : _firstTime
                                ? 'This phone keeps the name. No account.'
                                : 'Change it whenever. It stays on this table.',
                            textAlign: TextAlign.center,
                            style: NightPalette.serif(
                              size: 13,
                              style: FontStyle.italic,
                              weight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 22),
                          CustomPaint(
                            painter: const _ChipPainter(),
                            child: SizedBox(
                              width: 72,
                              height: 72,
                              child: Center(
                                child: Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: SeatChip.swatches[_chip].color,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFFC9A24A),
                                      width: 1.4,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            SeatChip.swatches[_chip].label,
                            style: NightPalette.inkOnCream(
                              size: 12,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            key: const Key('seat-name'),
                            controller: _name,
                            autofocus: _firstTime,
                            style: const TextStyle(
                              fontFamily: 'Playfair',
                              fontFamilyFallback: [
                                'Outfit',
                                'Georgia',
                                'serif',
                              ],
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF1A1208),
                              height: 1.25,
                            ),
                            cursorColor: NightPalette.brass,
                            cursorWidth: 2,
                            textAlign: TextAlign.center,
                            textCapitalization: TextCapitalization.words,
                            autocorrect: false,
                            enableSuggestions: false,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(16),
                            ],
                            decoration: const InputDecoration(
                              isDense: true,
                              filled: true,
                              fillColor: Color(0xFFF7EFD9),
                              hintText: 'Your name',
                              hintStyle: TextStyle(
                                fontFamily: 'Playfair',
                                fontFamilyFallback: [
                                  'Outfit',
                                  'Georgia',
                                  'serif',
                                ],
                                fontSize: 22,
                                fontWeight: FontWeight.w400,
                                color: Color(0xFF1A1208),
                                height: 1.25,
                              ),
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
                            onChanged: (_) {
                              setState(() {
                                if (_error != null) _error = null;
                              });
                            },
                            onSubmitted: (_) => _save(),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _error!,
                              style: NightPalette.serif(
                                size: 13,
                                color: const Color(0xFF8A3A28),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          Text(
                            'Chip color',
                            style: NightPalette.inkOnCream(
                              size: 12,
                              letterSpacing: 1.4,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            alignment: WrapAlignment.center,
                            children: [
                              for (var i = 0; i < SeatChip.swatches.length; i++)
                                GestureDetector(
                                  onTap: () => setState(() => _chip = i),
                                  child: Semantics(
                                    label: SeatChip.swatches[i].label,
                                    button: true,
                                    child: Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: SeatChip.swatches[i].color,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: i == _chip
                                              ? NightPalette.ink
                                              : const Color(0x88C9A24A),
                                          width: i == _chip ? 2.4 : 1,
                                        ),
                                        boxShadow: i == _chip
                                            ? const [
                                                BoxShadow(
                                                  color: Color(0x33000000),
                                                  blurRadius: 6,
                                                  offset: Offset(0, 2),
                                                ),
                                              ]
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (!_firstTime && !widget.session.seatingGuest) ...[
                            const SizedBox(height: 22),
                            Text(
                              'THE PAD',
                              style: NightPalette.inkOnCream(
                                size: 12,
                                letterSpacing: 1.8,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (widget.session.ledger.results.isEmpty)
                              Text(
                                'No finished match on this phone yet.',
                                textAlign: TextAlign.center,
                                style: NightPalette.serif(
                                  size: 13,
                                  style: FontStyle.italic,
                                  weight: FontWeight.w400,
                                ),
                              )
                            else ...[
                              Text(
                                key: const Key('you-wins'),
                                'Wins  ${widget.session.youWins}',
                                style: NightPalette.serif(
                                  size: 16,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                key: const Key('you-high'),
                                'High  ${ScoreCopy.comma(widget.session.youHighScore)}',
                                style: NightPalette.serif(
                                  size: 16,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              for (final pad in widget.session.recentPads.take(
                                4,
                              ))
                                Text(
                                  '${pad.winnerName}  ·  ${ScoreCopy.comma(pad.scores.fold<int>(0, (m, s) => s.score > m ? s.score : m))}  ·  first to ${ScoreCopy.comma(pad.playTo)}',
                                  textAlign: TextAlign.center,
                                  style: NightPalette.serif(
                                    size: 13,
                                    weight: FontWeight.w400,
                                  ),
                                ),
                            ],
                          ],
                          const SizedBox(height: 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (!_firstTime ||
                                  widget.session.seatingGuest) ...[
                                WalnutToken(
                                  label: widget.session.seatingGuest
                                      ? 'BACK TO\nFRIENDS'
                                      : 'BACK TO\nTHE ROOM',
                                  onTap: widget.session.cancelProfile,
                                  size: 88,
                                ),
                                const SizedBox(width: 16),
                              ],
                              WalnutToken(
                                key: const Key('take-chair'),
                                label: _firstTime
                                    ? 'TAKE THIS\nCHAIR'
                                    : 'KEEP\nTHIS CHAIR',
                                onTap: _save,
                                size: _firstTime ? 108 : 88,
                              ),
                            ],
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
      ),
    );
  }
}

class _ChipPainter extends CustomPainter {
  const _ChipPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
      c,
      r,
      Looks.imageTile(Looks.walnut, scale: 0.9, fallback: NightPalette.walnut),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xAAD4B36A),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
