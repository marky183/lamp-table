# Firebase for Lamp Table (friend async)

This environment has **no Firebase project credentials**. Friend async therefore runs on `LocalOnlineTransport` (in-memory two-seat harness) with `FirebaseTransport` stubbed and ready to flip on.

**Never commit secrets.** `google-services.json`, `GoogleService-Info.plist`, service-account JSON, and `.env` stay out of git.

## What to create

1. A Firebase project (any name). Enable **Anonymous Auth**. Email-link can wait until you want named friends.
2. **Cloud Firestore**, production or test mode, then replace the rules with `firestore.rules` in this folder.
3. Android: download `google-services.json` into `android/app/` (already gitignored).
4. iOS: download `GoogleService-Info.plist` into `ios/Runner/` (already gitignored).
5. Flutter: add to `pubspec.yaml` (do not add them until the project exists — they need native config):

```yaml
dependencies:
  firebase_core: ^3.15.2
  firebase_auth: ^5.7.0
  cloud_firestore: ^5.6.12
```

6. Run with a dart-define so the stub turns into a live transport:

```bash
flutter run --dart-define=LAMP_FIREBASE=true
```

## Document shape

Collection `matches/{matchId}` is exactly `MatchEnvelope.toJson()`:

| Field | Type | Meaning |
|---|---|---|
| `matchId` | string | Document id |
| `gameId` | string | `farkle` |
| `revision` | number | Optimistic lock. Submit fails if stale |
| `seatOwners` | map | `p0` / `p1` → Auth uid (or device id) |
| `hostDeviceId` | string | Host uid |
| `lastAuthorSeatId` | string | Last successful submit |
| `state` | map | `FarkleMatch.toJson()` |
| `kind` | string | `onlineAsync` |
| `updatedAt` | string ISO-8601 | Client timestamp; server `Timestamp` is fine |
| `inviteCode` | string | Short code the friend types |
| `talk` | map | Friends-only felt beats (`{beats: [...]}`). `patchTalk` updates this without bumping `revision` so a waiting chair can leave a note without stealing the turn lock. |

Turns are **not** a separate collection. The acting client applies `FarkleCommand` (including `faces` on a roll) through `FarkleModule`, then writes the new envelope. Both phones run the same engine.

## Authorship (server-side)

Rules in `firestore.rules`:

- Create: signed in, `seatOwners.p0 == request.auth.uid`.
- Update: signed in, `request.auth.uid == resource.data.seatOwners[resource.data.state.currentPlayer == 0 ? 'p0' : 'p1']` is too brittle because `currentPlayer` lives inside `state`. Prefer:

  `request.auth.uid == resource.data.seatOwners[request.resource.data.lastAuthorSeatId]`

  and `request.resource.data.revision == resource.data.revision + 1`.

The client still calls `GameModule.apply`, which throws `NotYourTurn`. Rules are the backstop, not the rules engine.

## Flip `FirebaseTransport`

`lib/transport/firebase_transport.dart` already implements `OnlineAsyncTransport`. Replace each `_notConfigured()` body with:

```dart
final doc = FirebaseFirestore.instance.collection('matches').doc(matchId);
```

- **host**: `doc.set(envelope.toJson())` after anonymous `signInAnonymously()`.
- **join**: transaction — set `seatOwners[seatId] = uid`, bump revision, optionally rename via the module.
- **load**: `doc.get()` → `MatchEnvelope.fromJson`.
- **submit**: transaction — read, `assertMaySubmit`, `module.apply`, write new json.
- **watch**: `doc.snapshots().map((s) => MatchEnvelope.fromJson(s.data()!))`.
- **abandon**: `doc.delete()` if you are the host.

Construct it from `main.dart` when `FirebaseTransport.isConfigured`:

```dart
final online = FirebaseTransport.isConfigured
    ? FirebaseTransport(network: network)
    : LocalOnlineTransport(bus: LocalOnlineBus.shared, network: network);
```

`TableSession` already takes `online:`.

## Airplane

Keep using `ConnectivityNetworkStatus`. `FirebaseTransport` throws `TransportOffline` before any SDK call when `network.isOnline` is false. Offline Farkle does not import Firebase.

## Emulator (optional)

```bash
firebase emulators:start --only auth,firestore
```

Point the stub at `localhost` with `useAuthEmulator` / `useFirestoreEmulator` behind a `--dart-define=LAMP_FIREBASE_EMU=true`. Still no secrets in the repo.
