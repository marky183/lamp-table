# Firebase wiring (morning)

This repo has **no Firebase project and no secrets**. Async friends already run on-device through `LocalAsyncTransport` using the same JSON envelope. To put that envelope on Firestore:

## 1. Project

1. Create a Firebase project (or reuse broskier’s).
2. Enable **Anonymous Auth** (and later Apple/Google if you want).
3. Enable **Cloud Firestore**.
4. Run FlutterFire in the app root (does not belong in git until you have the project):

```bash
dart pub global activate flutterfire_cli
flutterfire configure --project <project-id>
```

That writes `lib/firebase_options.dart`. Keep API keys out of commit if the team policy requires it; the FlutterFire options file is otherwise the usual client config.

## 2. Packages

```yaml
dependencies:
  firebase_core: ^3.8.0
  firebase_auth: ^5.3.0
  cloud_firestore: ^5.6.0
```

`main()`:

```dart
WidgetsFlutterBinding.ensureInitialized();
await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
```

## 3. Envelope (do not change scoring)

Collection `tables/{code}` (code is four characters, same alphabet as `InviteCode`):

```
code: string
gameId: "farkle"
host: { seatId, displayName, chipIndex, uid }
guest: { seatId, displayName, chipIndex, uid } | null
match: { ...FarkleMatch.toJson() }
revision: number
updatedAt: server timestamp
```

`MatchTransport.saveFriend` / `loadFriend` read and write that document. The engine only sees `FarkleMatch.fromJson(match)`.

## 4. Auth

On first sit-down after Firebase is live:

```dart
final cred = await FirebaseAuth.instance.signInAnonymously();
// store cred.user!.uid next to SeatProfile.seatId
```

The local `seatId` stays the stable game identity. `uid` is the security-rules principal.

## 5. Rules (start here, tighten later)

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /tables/{code} {
      allow read: if request.auth != null;
      allow create: if request.auth != null
                    && request.resource.data.host.uid == request.auth.uid;
      allow update: if request.auth != null
                    && (resource.data.host.uid == request.auth.uid
                        || resource.data.guest.uid == request.auth.uid);
    }
  }
}
```

A later pass should require `revision` monotonic and that only the current actor’s uid writes `match`.

## 6. Swap the implementation

```dart
MatchTransport transport = Firebase.apps.isEmpty
    ? LocalAsyncTransport(store)
    : FirestoreTransport(store, FirebaseAuth.instance, FirebaseFirestore.instance);
```

Keep `OfflineTransport` as the airplane fallback. Never call Firestore from `lib/engine/`.

## 7. iOS / Android

- iOS: add `GoogleService-Info.plist` via FlutterFire, not by hand in git if it is treated as secret.
- Android: `google-services.json` the same way.
- Web: the options file is enough.

Until that project exists, FRIENDS → MAKE A TABLE is the local simulation: sit as the other chair on this phone to take the guest pad.
