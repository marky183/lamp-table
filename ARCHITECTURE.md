# Lamp Table architecture

More games are coming, and Farkle must play **offline and online on the same engine**. This file is the contract. Visual chrome (title / profile / play look) and `physics_dice.dart` are owned elsewhere.

`cursor/farkle-engine-mechanics-00f4` is already on `main` (merge `bdcedf0`). This layer sits on that locked Official Farkle engine.

## Layers

```
shell (Flutter)
  ui/title, ui/profile, ui/home, ui/friends, ui/rules, ui/farkle, ui/shell/play_surface.dart
        │
        ▼
session/          TableSession — surfaces, AI timing, persistence, which transport
        │
        ▼
transport/        OfflineTransport | OnlineAsyncTransport
                  LocalOnlineHarness (in-process two-seat)
                  FirebaseTransport (stub until a project exists)
        │
        ▼
games/farkle/     FarkleModule — first GameModule
games/run/        RunModule — second GameModule (local this slice)
        │
        ▼
engine/           Pure rules. No Flutter, no I/O.
                  Farkle: match, scoring, house_rules, ai, dice_rng
                  Shared: GameModule, errors
```

| Folder | May import | Must not import |
|---|---|---|
| `engine/` | dart core | Flutter, persist, transport, ui |
| `games/farkle/` | `engine/` | Flutter, transport |
| `transport/` | `engine/`, `games/` | Flutter widgets, ui |
| `session/` | engine, games, transport, persist | page look, physics_dice |
| `ui/` | session, engine types it already paints | transport internals |

The next table game (31, gin, board) is a new `games/<name>/` module plus a `PlaySurface` case. It does not get a second networking stack.

## Engine

`FarkleMatch` is still the live rules object. Commands are JSON maps (`FarkleCommand`) so a turn looks the same in memory, in prefs, and in Firestore.

- `roll({faces})` — online replays the toss the acting phone already drew.
- `PlayMode.friendAsync` — two humans, no handoff overlay, no Lamp AI. Turns wait on the other device.
- Authorship is `actor.id`. The module throws `NotYourTurn` when someone else submits.

## Session

`TableSession` is the orchestrator.

- **You vs Lamp** and **pass-and-play** always use `OfflineTransport`. Airplane mode does not touch them.
- **Friend · async** uses `OnlineAsyncTransport`. Default in this repo: `LocalOnlineTransport` on an in-memory bus (two sessions, one process). If `LAMP_FIREBASE=true` and `FirebaseTransport.isConfigured`, `main.dart` can construct `FirebaseTransport` instead — same interface.
- Human BANK / ROLL / hold / Farkle / handoff go through `transport.submit`. The local AI still steps the live match on this phone, then the envelope is snapshotted.
- Local persistence (`TableStore`) keeps: last pad, our house, match envelope, seat profile, device id, last invite.

## Transport

`MatchEnvelope` is the document:

```
matchId, gameId, revision, seatOwners (seatId → deviceId),
hostDeviceId, lastAuthorSeatId, state (serialized FarkleMatch),
kind (offline | onlineAsync), updatedAt, inviteCode,
talk (friends-only felt beats; does not bump revision)
```

Submit:

1. Require a network only if `requiresNetwork` (online async).
2. Reject `RevisionConflict` when the client’s revision is stale.
3. Reject `NotYourSeat` when `seatOwners[author] != deviceId` (offline: the host device owns every chair).
4. `GameModule.apply` — `NotYourTurn` / `IllegalCommand`.
5. Persist `state = module.encode(match)`, bump `revision`.

Offline: one live `FarkleMatch` instance so dice physics and the AI keep the object they already hold.

Online: apply on a decoded copy, broadcast the new envelope. Faces travel in the roll command, so both seats see the same toss.

## Airplane mode

`NetworkStatus.isOnline` is the only reachability bit.

- Offline modes: ignore it. Deal, roll, bank, persist.
- Friend async: `host` / `join` / `submit` throw `TransportOffline`. The last envelope stays on the phone (readable). The play surface says the connection is gone. You vs Lamp and pass-and-play remain on the tray.
- Production uses `connectivity_plus`. Tests inject `ManualNetworkStatus`.

## Identity

No accounts on the phone today. Each install gets a `deviceId` in prefs. That id is the seat owner.

Firebase, when flipped on: Auth anonymous (and email-link later). Store `auth.uid` in `seatOwners` the same way `deviceId` is stored now. Do not put secrets in this repo.

## File ownership

| Keep off this branch unless a transport hook requires it | Why |
|---|---|
| `lib/ui/widgets/physics_dice.dart` | Dice-pour agent |
| Heavy title / profile / felt restyle | UI agent |

Title / profile / play chrome and `physics_dice.dart` stay on main. Architecture owns the transport, `PlayMode.friendAsync`, and the Friends pad wired to that transport (invite code, empty chair, sit-as-other-chair). Do not add a second networking stack.

## Tests

```
flutter test
```

New: `test/transport/` — envelope round-trip, turn authorship, not-your-turn, not-your-seat, revision conflict, two-seat harness, airplane vs offline modes.

## Flip Firebase on

See `firebase/README.md`. Until a project exists, friend async is the local two-seat harness plus this stub.
