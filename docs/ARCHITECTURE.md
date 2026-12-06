# Architecture

Lamp Table is a living-room shell. Farkle is game one. Run is game two (local, same tray). 31, gin, and the kids shelf plug in later without rewriting scoring.

The contract for growth is [ARCHITECTURE.md](../ARCHITECTURE.md) at the repo root. This note is the short map for the Friends pad.

```
UI (title, seat, room, friends, rules, play)
        │
TableSession   — navigation, identity, whose chair, airplane
        │
FarkleModule   — apply / encode / decode (lib/games/farkle)
        │
GameTransport  — JSON envelope. Never scores.
   ├── OfflineTransport        You vs Lamp, pass-and-play
   └── OnlineAsyncTransport    Friend async (local harness now; Firebase later)
        │
Farkle engine (pure Dart)    lib/engine — no Flutter, no network
```

## Identity

`SeatProfile` is local: display name, chip, stable `seatId`. Each install also has a `deviceId` that owns seats on an envelope. No account is required for solo or pass-and-play.

## Transports

| Mode | Transport | Seats |
|---|---|---|
| Solo vs Lamp | Offline | You + AI |
| Pass-and-play | Offline | 2–8 humans, hand-the-phone beat |
| Friends async | Online-async | Host + guest, invite code, empty-chair wait |

FRIENDS → MAKE A TABLE mints a four-character code and deals `PlayMode.friendAsync` on `OnlineAsyncTransport`. Sit-as-the-other-chair claims `p1` on this phone so morning tests can walk both sides without Firebase.

## Airplane

`NetworkStatus.isOnline` is the reachability bit. The Friends pad **Airplane** pill forces it down. That refuses create/join and converts an open shared table back to `OfflineTransport` with the same match. Solo and pass-and-play keep dealing.

## Firebase (morning)

No Firebase project is in this repo. `firebase/README.md` is the envelope wiring. `docs/FIREBASE.md` is the older seat-claim sketch. Swap `LocalOnlineTransport` for `FirebaseTransport` when a project exists. Do not put secrets in git.
