import 'package:flutter/material.dart';

import '../../session/table_session.dart';
import '../../theme/looks.dart';
import '../widgets/plaques.dart';

const farkleCoachBeats = <(String, String)>[
  ('Pour', 'Tap ROLL. The cup tips. Wait for the cubes to settle on the felt.'),
  (
    'Hold scorers',
    'Glow means it scores. Tap to hold. Tap again to let junk go.',
  ),
  ('BANK or ROLL REST', 'BANK locks the turn. ROLL REST pours what is left.'),
  (
    'Hand to · Lamp',
    'Hand to the next human. Lamp chairs play themselves. You vs Lamp is two chairs.',
  ),
];

/// Go Fish sit-down. Two beats. Never a cartoon, never a boxed title.
const fishCoachBeats = <(String, String)>[
  (
    'Ask',
    'Tap a rank you hold, then a chair. If they have it, you take those cards and ask again.',
  ),
  (
    'Go Fish · books',
    'None? Draw from the pond. Four of a rank is a book. Hand the phone to the next seat.',
  ),
];

/// Official Run sit-down. Never names a boxed title.
const runCoachBeats = <(String, String)>[
  (
    'Play · chip · draw',
    'Tap a card, then a matching open square. A chip sits. You draw.',
  ),
  (
    'Free corners',
    'The four corners are free. Every color can use them in a line of five.',
  ),
  (
    'Jacks',
    'Two eyes sit any open square. One eye lifts one unlocked opponent chip.',
  ),
  (
    'A run',
    'Five in a row is a run and locks. One chip may serve two runs; they share at most that chip.',
  ),
  (
    'Hand to · Lamp',
    'Hand to the next human. Lamp plays her chair. Cozy completes first; Sharp blocks harder.',
  ),
];

/// Short beats on the table — not a wall of text, never mid-pour or mid-chip.
class SitDownCoach extends StatelessWidget {
  const SitDownCoach({super.key, required this.session});

  final TableSession session;

  @override
  Widget build(BuildContext context) {
    if (!session.coachVisible) return const SizedBox.shrink();
    final beats = session.fish != null
        ? fishCoachBeats
        : session.run != null
        ? runCoachBeats
        : farkleCoachBeats;
    final beat = session.coachBeat.clamp(0, beats.length - 1);
    final pair = beats[beat];
    final last = beat >= beats.length - 1;
    final phone = MediaQuery.sizeOf(context).shortestSide < 600;

    return Material(
      type: MaterialType.transparency,
      child: CreamCard(
        key: Key('coach-slip-$beat'),
        padding: EdgeInsets.fromLTRB(phone ? 14 : 18, 12, phone ? 14 : 18, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${beat + 1} of ${beats.length}  ·  ${pair.$1}',
              key: const Key('coach-title'),
              textAlign: TextAlign.center,
              style: NightPalette.serif(size: 13, letterSpacing: 1.2),
            ),
            const SizedBox(height: 6),
            Text(
              pair.$2,
              key: const Key('coach-body'),
              textAlign: TextAlign.center,
              style: NightPalette.serif(
                size: phone ? 15 : 16,
                weight: FontWeight.w400,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                GoldPill(
                  key: const Key('coach-skip'),
                  label: 'Skip',
                  selected: false,
                  onTap: session.skipCoach,
                ),
                GoldPill(
                  key: const Key('coach-dont'),
                  label: "Don't show again",
                  selected: false,
                  onTap: session.dismissCoachForever,
                ),
                GoldPill(
                  key: const Key('coach-next'),
                  label: last ? 'Got it' : 'Next',
                  selected: true,
                  onTap: session.coachNext,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
