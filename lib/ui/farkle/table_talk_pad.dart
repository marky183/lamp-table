import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../../transport/table_talk.dart';
import '../widgets/plaques.dart';

/// Linen slip for friends-only table talk. One line on the felt, not a thread.
class TableTalkSheet extends StatefulWidget {
  const TableTalkSheet({super.key, required this.session});

  final TableSession session;

  @override
  State<TableTalkSheet> createState() => _TableTalkSheetState();
}

class _TableTalkSheetState extends State<TableTalkSheet> {
  final _note = TextEditingController();
  final _chair = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    _chair.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final felt = session.feltTalkLine;
    final waiting = session.chairNoteWaiting;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: session.hideTalkPad,
      child: Material(
        type: MaterialType.transparency,
        child: ColoredBox(
          color: Colors.black.withValues(alpha: 0.45),
          child: SafeArea(
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              padding: EdgeInsets.only(bottom: keyboard),
              child: Center(
                child: GestureDetector(
                  onTap: () {},
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      child: SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.88,
                        child: CreamCard(
                          key: const Key('table-talk-pad'),
                          padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
                          child: Column(
                            children: [
                              Text(
                                'TABLE TALK',
                                style: NightPalette.serif(
                                  size: 26,
                                  letterSpacing: 3.2,
                                ),
                              ),
                              Text(
                                '◆',
                                style: TextStyle(
                                  color: NightPalette.brass.withValues(
                                    alpha: 0.85,
                                  ),
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                'One line on the felt. Not a thread.',
                                textAlign: TextAlign.center,
                                style: NightPalette.serif(
                                  size: 13,
                                  style: FontStyle.italic,
                                  weight: FontWeight.w400,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Expanded(
                                child: SingleChildScrollView(
                                  keyboardDismissBehavior:
                                      ScrollViewKeyboardDismissBehavior.onDrag,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _SectionTitle('On the felt'),
                                      Text(
                                        felt ??
                                            waiting?.text ??
                                            'Nothing on the felt yet.',
                                        style: NightPalette.serif(
                                          size: 16,
                                          weight: FontWeight.w600,
                                          height: 1.4,
                                        ),
                                      ),
                                      if (session.canReactAtTable) ...[
                                        const SizedBox(height: 14),
                                        _SectionTitle('Canned'),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 8,
                                          children: [
                                            for (
                                              var i = 0;
                                              i < TableTalk.canned.length;
                                              i++
                                            )
                                              GoldPill(
                                                key: Key('talk-canned-$i'),
                                                label: TableTalk.canned[i],
                                                selected: false,
                                                onTap: () =>
                                                    session.postTableTalk(
                                                      text: TableTalk.canned[i],
                                                      kind: TableTalkKind
                                                          .reaction,
                                                    ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 14),
                                        _SectionTitle('A short note'),
                                        TextField(
                                          key: const Key('talk-note'),
                                          controller: _note,
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          inputFormatters: [
                                            LengthLimitingTextInputFormatter(
                                              TableTalk.maxNoteChars,
                                            ),
                                          ],
                                          style: NightPalette.serif(
                                            size: 16,
                                            weight: FontWeight.w500,
                                          ),
                                          cursorColor: NightPalette.brass,
                                          decoration: const InputDecoration(
                                            isDense: true,
                                            hintText: 'One line. Not a thread.',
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
                                        ),
                                        const SizedBox(height: 10),
                                        GoldPill(
                                          key: const Key('post-talk'),
                                          label: 'Put it on the table',
                                          selected: true,
                                          onTap: () => session.postTableTalk(
                                            text: _note.text,
                                          ),
                                        ),
                                      ] else if (!session
                                          .canLeaveChairNote) ...[
                                        const SizedBox(height: 14),
                                        Text(
                                          "The tray isn't yours right now.",
                                          style: NightPalette.serif(
                                            size: 14,
                                            style: FontStyle.italic,
                                            weight: FontWeight.w400,
                                          ),
                                        ),
                                      ],
                                      if (session.canLeaveChairNote) ...[
                                        const SizedBox(height: 16),
                                        _SectionTitle('Empty chair'),
                                        Text(
                                          'Leave a note for when they sit down.',
                                          style: NightPalette.serif(
                                            size: 14,
                                            weight: FontWeight.w400,
                                          ),
                                        ),
                                        TextField(
                                          key: const Key('talk-chair-note'),
                                          controller: _chair,
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          inputFormatters: [
                                            LengthLimitingTextInputFormatter(
                                              TableTalk.maxNoteChars,
                                            ),
                                          ],
                                          style: NightPalette.serif(
                                            size: 16,
                                            weight: FontWeight.w500,
                                          ),
                                          cursorColor: NightPalette.brass,
                                          decoration: const InputDecoration(
                                            isDense: true,
                                            hintText: 'For when they sit down.',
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
                                        ),
                                        const SizedBox(height: 10),
                                        GoldPill(
                                          key: const Key('post-chair-note'),
                                          label: 'Leave it in their chair',
                                          selected: true,
                                          onTap: () => session.postTableTalk(
                                            text: _chair.text,
                                            chair: true,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              WalnutToken(
                                key: const Key('close-talk-pad'),
                                label: 'PUT THE\nPAD DOWN',
                                onTap: session.hideTalkPad,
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
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label.toUpperCase(),
        style: NightPalette.serif(size: 12, letterSpacing: 2.2),
      ),
    );
  }
}
