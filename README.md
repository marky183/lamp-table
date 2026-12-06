# Lamp Table

A Flutter party-games table for playing at home: **Farkle**, **Run** (five chips in a row on a 10×10 board), **Go Fish**, and a shared **scorecard pad** for nights when you use real dice.

Games are local-first and work offline. A friends/async path is stubbed for later; there is no Firebase project in this repo.

This project was built with Grok / AI coding agents.

![Title screen](docs/screenshots/title.webp)

## What's in the box

- **Farkle** — six dice, race to 10,000, with a walnut cup and dice that pour onto the felt
- **Run** — chips on a ten-by-ten board, 2–8 chairs, teams or free-for-all (an original game; it is not Sequence)
- **Go Fish** — a kids table with animal ranks, 2–6 players
- **Scorecard pad** — post scores for a real table
- A phone-first shelf home screen, house rules, and pass-and-play hand-offs

See [ARCHITECTURE.md](ARCHITECTURE.md) and [docs/PRODUCT.md](docs/PRODUCT.md) for the engine layout and a longer product description.

## Tech stack

- Flutter / Dart (Android, iOS, and web)
- Game logic lives in pure Dart engines so a network layer can slot in later
- Local persistence for seats, pads, and sound settings

## Run it locally

You need the [Flutter SDK](https://docs.flutter.dev/get-started/install). Then:

```bash
flutter pub get
flutter test
flutter run
```

`flutter run -d chrome` is a good way to try the table in a browser. For a release Android APK:

```bash
flutter build apk --release
```

Without a keystore, that release build is debug-signed and only for sideloading. To sign with your own upload key, copy `android/key.properties.example` to `android/key.properties` (gitignored) or set the `LAMP_KEYSTORE_*` variables in `.env.example`. Never commit a `.jks`, `.keystore`, or `key.properties`. See [docs/SIGNING.md](docs/SIGNING.md).

## License

MIT. See `LICENSE`.
