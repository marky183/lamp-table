import 'package:flutter/material.dart';

import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../widgets/plaques.dart';

/// Living-room Help plaque. Opens from the room rail or the play crown.
class HelpSheet extends StatelessWidget {
  const HelpSheet({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: session.hideHelp,
      child: ColoredBox(
        color: Colors.black.withValues(alpha: 0.45),
        child: SafeArea(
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
                      key: const Key('help-sheet'),
                      padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
                      child: Column(
                        children: [
                          Text(
                            'HELP',
                            style: NightPalette.serif(
                              size: 26,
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
                            session.fish != null
                                ? 'A short sit-down. The cards stay on the felt.'
                                : session.runNight
                                ? 'A short sit-down. The chips stay on the felt.'
                                : 'A short sit-down. The dice stay on the felt.',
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
                              child: session.fish != null
                                  ? _FishHelp(session: session)
                                  : session.runNight
                                  ? _RunHelp(session: session)
                                  : const _FarkleHelp(),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (session.runNight || session.fish != null)
                                GoldPill(
                                  key: const Key('help-coach'),
                                  label: 'Sit-down coach',
                                  selected: true,
                                  onTap: session.startCoach,
                                )
                              else
                                GoldPill(
                                  key: const Key('help-hall'),
                                  label: 'Hall of Fame',
                                  selected: true,
                                  onTap: session.openHall,
                                ),
                              if (session.runNight || session.fish != null)
                                GoldPill(
                                  key: const Key('help-hall'),
                                  label: 'Hall of Fame',
                                  selected: false,
                                  onTap: session.openHall,
                                )
                              else
                                GoldPill(
                                  key: const Key('help-coach'),
                                  label: 'Sit-down coach',
                                  selected: true,
                                  onTap: session.startCoach,
                                ),
                              GoldPill(
                                key: const Key('help-hush'),
                                label: session.audioHushed
                                    ? 'Room is hushed'
                                    : 'Hush the room',
                                selected: session.audioHushed,
                                onTap: session.toggleHush,
                              ),
                              GoldPill(
                                key: const Key('help-close'),
                                label: 'Back to the table',
                                selected: false,
                                onTap: session.hideHelp,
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

class _FarkleHelp extends StatelessWidget {
  const _FarkleHelp();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Title('How to play Farkle'),
        _Body(
          'Official is simple. Pour six ivory cubes. Something has to score or the turn is a Farkle and the unbanked points walk. Hold the scorers, then BANK them or ROLL REST. Race to the pad line — Official is 10,000, and you need 500 in one turn to get on the board.',
        ),
        SizedBox(height: 12),
        _Title('The buttons'),
        _Row(
          'BANK',
          'Locks this turn on the pad. Dead until the hold is legal and the opening is met.',
        ),
        _Row(
          'ROLL / ROLL REST',
          'Pours the cup. ROLL REST pours only what you left live.',
        ),
        _Row('LEAVE', 'Asks first. STAY keeps you in the chair.'),
        _Row('TRAY', 'Parks the match. The tray remembers; nobody is wiped.'),
        _Row(
          'SCORE',
          'The top plaque. The race, the official lines, this toss. Stands do not open it.',
        ),
        _Row(
          'Hand to',
          'Pass-and-play. The next chair takes the phone. Scores stay on the pads.',
        ),
        _Row(
          'Table talk',
          'The felt remarks on a bank, hot dice, a Farkle, the opening, last round, and the close. One short line. Friends can still say something on a shared table. Not a chat.',
        ),
        SizedBox(height: 12),
        _Title('Pause is the tray'),
        _Body(
          'There is no freeze button. Put the tray down. The match waits on this phone. Come back when the room is ready.',
        ),
        SizedBox(height: 12),
        _Title('Pass-and-play'),
        _Body(
          'Two to eight seats, one phone. After a bank or a Farkle you Hand to the next human. Lamp chairs pour themselves. When she Farkles the table holds a curtain — who missed, the turn is gone, whose cup is next. The miss stays a moment; one tap hands the cup. At five to eight the race and stands stay readable on the curtain.',
        ),
        SizedBox(height: 12),
        _Title('You vs Lamp'),
        _Body(
          'Lamp can sit any chair but yours, from You vs Lamp up to seven Lamps at eight seats. She rolls, holds, and banks on her own. A Lamp Farkle never skips past you — the curtain names her miss, the turn gone, and whose cup is next. One tap after the hold. Fill the rest with Lamp, or tap a chair. Mood is Cozy / Steady / Sharp for every Lamp. Cozy banks early. Steady is Official-ish. Sharp presses her luck. The last mood stays in Our house.',
        ),
        SizedBox(height: 12),
        _Title('House pad'),
        _Body(
          'Pick up the tray: how many chairs, then names — Lamp chairs if mixed — then deal. Official / Our house / Kids stay one tap behind. Opening 0 · already on, 350, 500 · Official, or 1,000. Players: You + Lamp, then 2–8 pass, then Friend · async. Chairs: All human or Fill rest with Lamp. Last round after the first bank to the line is Official; every other chair gets one more turn. Custom lines keep as Our house. The pad locks when the first die hits.',
        ),
        SizedBox(height: 12),
        _Title('The needle and the pad'),
        _Body(
          'The console needle lifts the jazz bed and the table stings. A six-die Farkle — the rarest of all Farkles — gets its own sting. Scorecard mode keeps names and posts turns for a physical cup. Friends invite codes are coming.',
        ),
        SizedBox(height: 12),
        _Title('Rematch and YOU'),
        _Body(
          'When the pad closes, deal again from the tray. Wins, a high score, and recent pads live on YOU. The Hall of Fame keeps every named chair — Farkles, banks, comebacks — from dice nights and the scorecard. Nothing leaves this phone. The shelf holds the dice tray, a pencil pad for a physical cup, and the Run box. Six can sit 3×2 or 3v3; eight can sit 4×2 or 4v4. Teammates share a color. Tap Lamp on a chair — she plays herself, Cozy / Steady / Sharp. Hand to is humans only. 31 and gin wait in the grown-up drawer. The lower kids drawer sits Go Fish tonight. Old Maid, Memory, Crazy Eights, and War still wait — coming to this shelf, not a cartoon reskin.',
        ),
        SizedBox(height: 12),
        _Title('How to play Run'),
        _Body(
          'Same living room, chips instead of dice. Play a card, place a chip on a matching open square, then draw. Five in a row is a run and locks. Free corners count for every color. Pictures: Official, shuffle each deal, mirror or rotate Official, or Lantern. Kids night uses Lantern. Keep a live picture as Our house. The picture locks on the first chip.',
        ),
      ],
    );
  }
}

class _FishHelp extends StatelessWidget {
  const _FishHelp({required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GoldPill(
          key: const Key('help-coach-top'),
          label: 'Sit-down coach',
          selected: true,
          onTap: session.startCoach,
        ),
        const SizedBox(height: 12),
        const _Title('How to play Go Fish'),
        const _Body(
          'Ask a chair for a rank you hold. If they have any, you take them and ask again. If not, Go Fish — draw from the pond. Drawing the rank you asked keeps your turn. Four of a rank is a book and leaves the hand. Most books wins.',
        ),
        const SizedBox(height: 12),
        const _Title('The buttons'),
        const _Row(
          'A rank, then a chair',
          'Tap a card in your rack, then ASK on a chair.',
        ),
        const _Row('Go Fish', 'They have none. Draw one from the pond.'),
        const _Row('Books', 'Four of a rank lays itself on the felt.'),
        const _Row(
          'Hand to',
          'The next seat takes the phone. Lamp plays herself if she sits.',
        ),
        const _Row(
          '2 · 3 · 4',
          'Count the chairs before the first ask. Then the deal locks.',
        ),
        const _Row('HELP', 'This plaque. The sit-down coach is at the top.'),
        const _Row('LEAVE', 'Asks first. STAY keeps you in the chair.'),
        const _Row(
          'TRAY',
          'Parks the match. The pond remembers; nobody is wiped.',
        ),
        const SizedBox(height: 12),
        const _Title('Pause is the tray'),
        const _Body(
          'There is no freeze button. Put the tray down. The match waits on this phone. Come back when the room is ready.',
        ),
      ],
    );
  }
}

class _RunHelp extends StatelessWidget {
  const _RunHelp({required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GoldPill(
          key: const Key('help-coach-top'),
          label: 'Sit-down coach',
          selected: true,
          onTap: session.startCoach,
        ),
        const SizedBox(height: 12),
        const _Title('How to play Run'),
        _Body(
          'Play a card, place a chip on a matching open square, then draw. Five in a row is a run and locks. Free corners count for every color. A two-eyed jack sits any open square. A one-eyed jack lifts one unlocked opponent chip. A dead card — both pictures already covered — may be exchanged once before you play. Official: one chip may serve two runs, and they share at most that chip.',
        ),
        SizedBox(height: 12),
        _Title('The buttons'),
        _Row(
          'Card then square',
          'Tap one card. Brass lights only the squares that card may play — empty matches, a two-eyed open square, or an unlocked opponent chip. Occupied twins, locked runs, and dead cards stay dark. Tap the card again to put the glow out.',
        ),
        _Row(
          'Dead card',
          'Both pictures covered. Exchange once before you play.',
        ),
        _Row(
          'Hand to',
          'The next human takes the phone. Lamp chairs play themselves.',
        ),
        _Row(
          'HOUSE',
          'The picture and the chairs. Locks when the first chip sits.',
        ),
        _Row(
          'HELP',
          'This plaque. The sit-down coach is at the top. Never over a chip in flight.',
        ),
        _Row('LEAVE', 'Asks first. STAY keeps you in the chair.'),
        _Row('TRAY', 'Parks the match. The tray remembers; nobody is wiped.'),
        SizedBox(height: 12),
        _Title('Pictures'),
        _Body(
          'Official is the stock 10×10 — two of every card, free corners, jacks never pictured. Shuffle each deal keeps those cards and finds new places. Mirror and Rotate flip Official. Lantern sits suits in bands, twins together — easier to read. Keep this picture stores a live board as Our house. Kids night uses Lantern.',
        ),
        SizedBox(height: 12),
        _Title('Teams · 2–8'),
        _Body(
          'Two to eight chairs. 1v1, free-for-all at 3 / 5 / 7, 2v2 / 3×2 / 4×2 opposite, plus 3v3 at six and 4v4 at eight. Deal follows chairs, not the team split: 7 / 6 / 6 / 5 / 5 / 5 / 4. Team nights need two runs a side; free-for-all needs one. Partners share a color — Bone, Brick, Brass, Pine.',
        ),
        SizedBox(height: 12),
        _Title('You vs Lamp'),
        _Body(
          'Lamp can sit any chair but yours. She plays her own card. Fill the rest with Lamp, or tap a chair — do not type Lamp as a human name. Mood is Cozy / Steady / Sharp for every Lamp. Cozy completes first. Steady is Official-ish. Sharp blocks harder. Hand to is humans only. The last mood stays in Our house.',
        ),
        SizedBox(height: 12),
        _Title('House pad'),
        _Body(
          'Official / Our house / Kids pick the picture. Then Official picture, Shuffle each deal, Mirror Official, Rotate Official, or Lantern. Count the chairs on the tray first. The picture can change until someone plays; seating locks when the board is dealt. Put the tray down to park.',
        ),
        SizedBox(height: 12),
        _Title('Pause is the tray'),
        _Body(
          'There is no freeze button. Put the tray down. The match waits on this phone. Come back when the room is ready.',
        ),
      ],
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.label);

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

class _Body extends StatelessWidget {
  const _Body(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: NightPalette.serif(
        size: 15,
        weight: FontWeight.w400,
        height: 1.45,
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: NightPalette.serif(size: 14, weight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: NightPalette.serif(
                size: 14,
                weight: FontWeight.w400,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
