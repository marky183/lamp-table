# Audio audit

Current pack, before the parlor pass. Every file is an original render from
`tool/gen_table_audio.py`: mono 16-bit WAV at 22,050 Hz. Nothing here is a
recording of wood, felt, bone, or paper. The dice hits are filtered noise and
damped tones. The beds are additive synth chords meant to suggest Rhodes, bass,
and brushes.

Pack size: 53 files, 4,325,006 bytes (about 4.1 MB). The four beds are
3,528,176 bytes of that.

## Music

| File | Size | Length | Where it plays | How it sounds |
| --- | ---: | ---: | --- | --- |
| `music/after_midnight.wav` | 882,044 | 20.00 s | Album 0 loop, `TableAudio.startBed` | Soft synth pad and a simple bass pulse. No real piano or room. The 20 s loop is obvious. |
| `music/sunday_gin.wav` | 882,044 | 20.00 s | Album 1 loop | Same generator, different chord cycle. Still synthetic. |
| `music/kitchen_radio.wav` | 882,044 | 20.00 s | Album 2 loop | Same generator. Thin and dry. |
| `music/low_light.wav` | 882,044 | 20.00 s | Album 3 loop | Same generator. Quiet, but not a parlor recording. |

Music starts from `TableSession._applySound` / `setNeedle`. The Music switch and
the speaker icon both set `TableAudio.muted`. Volume scales the bed.

## Sound effects

Triggers are in `lib/session/table_session.dart`, `lib/ui/widgets/physics_dice.dart`,
and `lib/ui/fish/fish_page.dart`. The shelf has no sound cues.

| Files | Size each | Length | Trigger | How it sounds |
| --- | ---: | ---: | --- | --- |
| `pour_1..4.wav` | 27,386 | 0.62 s | Farkle roll, before the toss | Noise burst meant to be a cup pour. No leather, no dice rattle. |
| `settle_1..4.wav` | 18,566 | 0.42 s | After a scoring roll, and on each die bounce in the pit | Short synthetic click. Repeats feel identical. |
| `hold_1..4.wav` | 3,572 | 0.08 s | Tap a die into or out of the kept strip | Tiny tick. Not a die set down on wood. |
| `bank_1..4.wav` | 12,392–20,330 | 0.28–0.46 s | Farkle bank, Scorecard post | Rising synthetic chime. Arcade, not chips. |
| `hot_1..4.wav` | 14,156–22,976 | 0.32–0.52 s | Hot dice, all six scoring | Brighter version of the bank chime. |
| `farkle_1..4.wav` | 16,802–29,150 | 0.38–0.66 s | Farkle, heavier on a streak; Scorecard skip | Low synthetic thud with a buzz edge. |
| `six_die_1..2.wav` | 37,528 | 0.85 s | Six-die Farkle | Longer synth sting. |
| `hand_1..3.wav` | 9,746 | 0.22 s | Hand-to on Farkle, Run, and after a Farkle bank | Short whoosh. Not a card or a cup passed across the table. |
| `win_1..3.wav` | 37,528 | 0.85 s | Game over, and the Go Fish book beat | Synth flourish. The book uses this same sting. |
| `card_1..4.wav` | 6,218 | 0.14 s | Run card play, Go Fish give / draw beat | Paper-like noise, very short and samey. |
| `chip_1..4.wav` | 7,100 | 0.16 s | Run chip placed, layered under the card | Small synthetic tick. |
| `lift_1..3.wav` | 6,658 | 0.15 s | One-eyed jack lifts a chip | Same family as the chip tick. |
| `lock_1..3.wav` | 16,802 | 0.38 s | A Run locks | Short synth hit. |
| `dead_1..3.wav` | 8,864 | 0.20 s | Dead-card trade | Soft noise swipe. |

## Settings

SFX, Music, and Voice are separate switches. The speaker icon turns all three
off or all three on. Volume is one gain on the bed and the effects. Help can
hush the bed and the softer felt sounds. Widget tests record cues and stay
silent.

## What sounds cheap

- 22 kHz mono keeps the beds dull and the hits papery.
- Bank, hot dice, win, and the book are tonal synths, not objects on a table.
- Pour and settle do not sound like a cup or dice on felt.
- Four album names share one generator, so the music never becomes a real loop of a room.
- There is no cup shake before the pour, and plaque taps are silent.
