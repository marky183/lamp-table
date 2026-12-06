# TestFlight — follow-on (after Play internal)

Play internal is the first store path. Use [PLAY_INTERNAL.md](PLAY_INTERNAL.md) now. This page is iOS only.

## Already in the iOS runner

- Bundle id: `com.broskier.lampTable`
- Display name: Lamp Table
- Version: `pubspec.yaml` `1.0.0+1`
- Shake-to-roll: `NSMotionUsageDescription`
- Portrait + landscape iPhone; all orientations on iPad

## Needs an Apple Developer team

1. Apple Developer Program **Team ID**. This repo has no `DEVELOPMENT_TEAM` — do not invent one.
2. Xcode → `ios/Runner.xcworkspace` → Runner target → Signing & Capabilities → your team, Automatic.
3. [App Store Connect](https://appstoreconnect.apple.com) app with bundle id `com.broskier.lampTable`.
4. On a Mac:

   ```bash
   flutter pub get
   flutter build ipa --release
   ```

   Upload via Transporter or Organizer. Invite internal testers on the TestFlight group.
5. Export compliance: HTTPS only / no custom crypto unless that changes.

This Linux agent cannot archive an IPA (no Xcode).
