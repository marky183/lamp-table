# Lamp Table

A premium family table-games app. Working name **Lamp Table**. Built as a Flutter app for iOS, Android, and web.

Farkle is game one. **Run** is game two — chips on a ten-by-ten board, five in a row. 31, gin, and the kids shelf stay in the drawer. They do not belong in the Farkle engine.

The phone home is a scaled shelf: wordmark, a time-of-day greeting, filter chips (All / Dice / Cards / Board / Kids), pinned felt cards plus a scorecard pad, and a two-column tile grid. Play opens a setup sheet (chairs, one table-wide Lamp mood, house rules) and deals through the existing Farkle, Run, and Go Fish flows. Sample tiles stay behind `--dart-define=LAMP_SHELF_SAMPLES=true` and are omitted from release builds.

This slice is a living-room table: a complete **Farkle**, plus a playable Official **Run** (2–8 chairs, teams or free-for-all, pass-and-play). Offline play never needs a network. Friend async is still Farkle-only (local two-seat harness now; Firebase when a project exists).

Read [ARCHITECTURE.md](ARCHITECTURE.md) before adding a game or a second networking stack.

The room is photographed materials — forest-green felt nap, walnut grain, a mid-century console. First launch is the living room: the lamp comes up, then a shelf on the felt — a walnut **dice tray** (Farkle), a cream **scorecard pad** with a pencil (physical-dice night), and a lacquered **board box** (Run). A lower **kids drawer** sits **Go Fish** tonight (pass-and-play, books of four, same walnut table). Old Maid, Memory, Crazy Eights, and War still tease — coming boxes, not a cartoon reskin. **SIT DOWN** still takes a chair. Your seat (name + chip + a stable local id) stays on this phone. **FRIENDS** opens a shared-table pad. **YOU** edits the seat. On portrait phone, **BANK** / **ROLL** (and **ROLL REST**) sit big in the bottom walnut rail above the home indicator; **LEAVE** / **SCORE** are labeled plaques on the crown — no mystery diamonds. Score copy on tan or linen sits on a cream slip (dark ink) or a walnut slip (ivory). Pass-and-play uses a full-screen **Hand to [Name]** beat. A roll shakes the walnut cup, tips it on the held lip, and pours ivory cubes onto the felt. They leave staggered, bounce two to four times with cube contacts, then settle before the scoring glow fades in. Reduced motion skips the tumble and crossfades a short scatter.

## What you can play

**Offline (always, including airplane)**

- **Official Farkle** — six dice, race to 10,000, 500 to get on the board, hot dice on. First bank to the line starts a last round: every other chair gets one more turn, then highest pad wins
- **Tray setup** — how many chairs, then names, then deal. Pick dice, a scorecard, or **Run · chips on the board**. Friends invite is a stub (“Friends coming”)
- **Official Run** — 10×10 lacquered card-stock on a walnut tray, free corners as brass pins, chips sitting in the square (locked runs take a brass bezel). Hold one card and brass lights only the squares that card may play (empty matches, a two-eyed open square, or an unlocked opponent chip). Occupied twins, locked runs, and dead cards stay dark. Portrait and landscape pinch-zoom the board (landscape also hints to pinch); empty cells stay mid-tan so Bone ivory chips silhouette. Play a card, place a chip, draw. Two-eyed jacks sit any open square; one-eyed jacks lift an unlocked opponent chip — the hand face shows one pupil or two. Five in a row is a **run** and locks. 2–8 chairs: 1v1, FFA at 3/5/7, 2v2 / 3×2 / 4×2 opposite, plus 3v3 at six and 4v4 at eight. Deal follows chairs, not the team split: 7 / 6 / 6 / 5 / 5 / 5 / 4. Team modes need 2 runs a side; FFA needs 1. Mix humans and Lamp; Hand to is humans only. House pad / tray: pick the picture before the first chip — Official (default), shuffle each deal, mirror or rotate Official, or Lantern (paired suits). Keep a live picture as Our house. Kids night uses Lantern. Same Path 2 rules: free corners, two of every non-jack, jacks never on the board. The picture locks on the first play.
- **Go Fish** — kids drawer, same felt. Standard 52, ask for a rank you hold, Go Fish from the pond, books of four. 2–4 pass-and-play seats (optional Lamp). Larger cream cards, Hand to the next chair. The other four kids boxes stay a tease.
- **Scorecard** — named physical-dice night: tap or type scores and they add into the running total, a felt turn log, same last-round rule, match persists. Named chairs are remembered across nights
- **Hall of Fame** — local plaque of wins, Farkles, highest banks, comebacks, hot dice, and six-die Farkles from dice nights and the scorecard. Open from sit-down, the room, Help, or the scorecard crown
- **Needle** — tap the record player to lift it (bed + stings off). Help → **Hush the room** keeps a whisper. Beds are warm lounge loops; dice SFX are wood/felt hits, not MIDI beeps. Run nights add cardstock discard, chip sit/lift, a locked run, dead-card trade, Hand to, and the close — same needle and hush.
- **House rules pad** — Official / Our house / Kids presets. Opening knob is 0 / 350 / 500 / 1,000 (Official 500; Our house and Kids already on). Last-round knob (Official on). Custom lines persist as Our house. Rules lock on the first roll
- **You vs Lamp** — a competent local AI with a Cozy / Steady / Sharp mood on the names tray and the house pad (last choice stays in Our house). Any 2–8 table can mix humans and Lamp chairs (fill the rest, tap a chair, or type Lamp). Hand to is humans only; Lamp plays herself. When she Farkles the table holds a curtain — who missed, the turn is gone, whose cup is next. A Farkle sting plays; the miss stays a moment so one tap hands the cup.
- **Pass-and-play** — 2–8 seats with a full-screen hand-the-phone beat between humans. A Lamp Farkle uses that same living-room beat so the miss is never silent
- **Table talk** — the felt remarks on a bank, hot dice, a Farkle (including six-die), the opening, last round, and the close. End of night / leave keeps one local match note (who won, closest chase, biggest bank, most Farkles). Friends still have the TALK pad. Not a chat app. No network.
- **Sit-down coach** — four short Farkle beats on first dice deal; five short Run beats on first chip deal (play · chip · draw, free corners, jacks, what a run is, Hand to · Lamp). Skip or don’t show again — each game remembers on its own. Reopen from Help
- **Help** — `?` / HELP on the room rail and the play crown. Farkle nights: how to play, buttons, tray, Hand to, Lamp, house pad, YOU. Run nights: how to play, buttons, pictures (Official / shuffle / mirror / Lantern), teams 2–8, Lamp, house pad. Never over a pour or a chip in flight
- **Shake to roll** on a phone, with a Roll button as the fallback (and the only roll on web)
- Last pad, the in-progress match, finished-match results (wins / high score / recent pads), the player roster, Hall of Fame careers, and your local seat (name + chip) persist on the phone

**Online-async (this build)**

- **FRIENDS → MAKE A TABLE** issues a four-character code
- Second chair starts empty; after you bank, this phone waits
- **Sit as the other chair** on this device simulates the friend’s pad (same envelope Firestore will carry)
- House-rules **Friend · async** deals the same two-seat table without the Friends pad
- **Airplane** refuses new codes and falls a shared table back to local play
- **Table talk** — friends-only, match-scoped. Canned reactions and a short note on your turn / when you bank or Farkle. Empty-chair async can leave a note for when they sit. Travels on the match envelope (offline + local harness). Not a DM thread. No Firebase required.
- No Firebase project is wired yet — see `firebase/README.md` and `docs/FIREBASE.md`

## Official scoring (unit tested)

| Combination | Score |
|---|---|
| Single 1 | 100 |
| Single 5 | 50 |
| Three of a kind | 1s = 1,000, else face × 100 |
| Four / five / six of a kind | 2× / 3× / 4× the triple |
| Straight 1–6 | 1,500 |
| Three pairs | 1,500 |
| Two triples | 2,500 |

You must score on every roll or Farkle. After the pour, scoring dice glow. Tap those to hold, then **ROLL REST**. Official opening is 500 — BANK lights once the pending hold meets it (or you are already on the board). A bad hold names the leftover die so you can tap it off and keep going.

Kids preset: play to 5,000, no opening threshold, hot dice on.

## Run

Needs the [Flutter SDK](https://docs.flutter.dev/get-started/install) (3.32+).

```bash
flutter pub get
flutter run                 # pick iOS, Android, or Chrome
flutter run -d chrome       # desktop web
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 43173
```

iOS and Android are first-class. Web is for preview. Phone portrait is the play target; tablet landscape should still read. **Play internal is the first store path** — [docs/PLAY_INTERNAL.md](docs/PLAY_INTERNAL.md). Release APKs that should install as updates use the upload key in [docs/SIGNING.md](docs/SIGNING.md). TestFlight is follow-on — [docs/TESTFLIGHT.md](docs/TESTFLIGHT.md).

## Test

```bash
flutter test
```

`test/engine/` covers official scoring variants, house-rule knobs, Official last-round rebuttal, six-die Farkle, scorecard pads and turn logs, Farkle penalties, hot dice, the opening threshold, leftover-toss Farkle, pass-and-play handoff, mixed human+Lamp tables (2–8), persistence snapshots, Ivory-die painting, full Official climbs to 10,000 (You vs Lamp, all-human pass, and mixed chairs), Official Run (2–8 seat/team matrix, deal, jacks, dead cards, run detect/lock, win), Run board pictures (Official / shuffle / mirror / rotate / Lantern / custom), and Run Lamp AI (legal play, teams, no hang).

`test/persist/` covers the pad ledger, named roster, and Hall of Fame careers.

`test/transport/` covers envelope round-trip, turn authorship, not-your-turn / not-your-seat, revision conflicts, the two-seat harness, and airplane mode vs offline play.

`test/session/friends_async_test.dart` covers the Friends pad: invite codes, empty chair, sit-as-other-chair, and airplane fallback.

The engine is pure Dart (`lib/engine/`) and does not import Flutter. Farkle and Run are `GameModule`s (`lib/games/farkle/`, `lib/games/run/`). Farkle turns go through `lib/transport/`. Run is local this slice.

## Layout

- `lib/engine/` — pure rules (Farkle + Run + `GameModule`)
- `lib/games/farkle/` — first GameModule (apply / encode / decode)
- `lib/games/run/` — second GameModule (`id: run`)
- `lib/games/catalog.dart` — unlocked Farkle + Run; 31 / gin stay locked; kids drawer teases five coming boxes (no poker)
- `lib/ui/run/` — thin board, near-rail hand, Hand to
- `lib/transport/` — OfflineTransport, OnlineAsyncTransport, local harness, Firebase stub
- `lib/session/` — orchestration (TableSession)
- `lib/persist/` — last pad, match envelope, pad ledger (wins / high scores), local seat, friend-table documents
- `lib/ui/title/` — first-launch sit-down
- `lib/ui/profile/` — name, chip, and the pad record (wins / high / recent)
- `lib/ui/home/` — living room and the tray
- `lib/ui/friends/` — invite code / empty chair
- `lib/ui/rules/` — house-rules pad
- `lib/ui/farkle/` — the turn: score pads, tray, BANK / ROLL
- `lib/ui/shell/` — game-agnostic play slot

The lamp comes up on first launch. Sit down, give the table a name, then deal Farkle. Returning phones skip the title if a seat is already saved. FRIENDS opens the shared-table pad. YOU on the rail edits the local seat.

See `ARCHITECTURE.md`, `docs/ARCHITECTURE.md`, `firebase/README.md`, and `docs/FIREBASE.md`.
