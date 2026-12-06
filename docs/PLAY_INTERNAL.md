# Play internal — ship checklist

Phone chrome and the Official pour are already in the app. This is the **first store path**. Testers play offline (You vs Lamp, pass-and-play). No Firebase. TestFlight is follow-on — see [TESTFLIGHT.md](TESTFLIGHT.md).

Package name / `applicationId`: **`com.broskier.lamp_table`**  
Label: **Lamp Table**  
Version: `pubspec.yaml` `1.0.0+1` → `versionName` 1.0.0, `versionCode` 1  
`minSdk` / `targetSdk`: Flutter defaults (3.47: min 24). Do not change them for this track.

## Already in the repo

- `applicationId` and namespace `com.broskier.lamp_table`
- Felt / ivory adaptive launcher + legacy mipmaps (`tool/generate_store_icons.py`)
- Felt splash (`@color/felt_deep`)
- `INTERNET` for airplane / reachability only; accelerometer is optional (ROLL still works)
- Release signing reads **local** `android/key.properties`, or `LAMP_KEYSTORE_*` env vars when that file is absent. See [SIGNING.md](SIGNING.md)
- Without either, `flutter build apk --release` debug-signs for **sideload only**

## Needs a Play Console account (cannot be done in this repo)

1. A Google Play developer account (one-time enrollment).
2. Your **upload keystore**. Generate it on **your** machine. Never commit it. Never use a cloud-agent key.

## One sitting, once you have Play Console

### 1. Upload key (once, keep the JKS forever)

```bash
cd android
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias upload
cp key.properties.example key.properties
```

Edit `android/key.properties` with the four values. Paths are relative to `android/`:

```
storePassword=…
keyPassword=…
keyAlias=upload
storeFile=upload-keystore.jks
```

Back up `upload-keystore.jks` + passwords offline. Losing them blocks updates unless Play App Signing can reset the upload key.

### 2. Create the Play app

1. [Play Console](https://play.google.com/console) → Create app → **Lamp Table**.
2. Default language, free/paid, declarations.
3. Package name when asked: **`com.broskier.lamp_table`**. This must match `applicationId` and cannot change later.
4. **Testing → Internal testing** → create the track. Add testers (emails or a Google Group).
5. **App integrity → App signing**: leave **Play App Signing** on (default). You sign with the upload key; Google holds the app-signing key.

### 3. Build the AAB (Mac or Linux with Android SDK)

```bash
flutter pub get
flutter build appbundle --release
```

Output: `build/app/outputs/bundle/release/app-release.aab`

Confirm the Gradle warning about debug signing does **not** appear. If it does, `key.properties` or the JKS path is wrong — do not upload.

### 4. Upload and invite

1. Internal testing → Create new release → upload the AAB.
2. Release name `1.0.0 (1)` is fine.
3. Save → Review → Start rollout to internal testing.
4. Testers open the opt-in link from the track (not the public store listing).
5. First review can take hours; internal is usually faster than production.

### 5. Store listing (minimum so testers can install)

Play still wants a short listing even on internal: title **Lamp Table**, short description, 512×512 icon (`android/store/ic_launcher_512.png`), and a couple of phone screenshots. Graphic assets can stay rough for internal.

## Sideload (no Play, this VM or a device)

If `android/key.properties` is missing:

```bash
flutter build apk --release
```

APK: `build/app/outputs/flutter-apk/app-release.apk` — **Android Debug** signed (`CN=Android Debug`). Install with `adb install -r`. **Do not upload this APK or AAB to Play.**

This environment built those debug-signed binaries (no upload keystore present):

- `build/app/outputs/flutter-apk/app-release.apk` (also `/opt/cursor/artifacts/lamp_table-1.0.0-debugsigned.apk`)
- `build/app/outputs/bundle/release/app-release.aab` (also `/opt/cursor/artifacts/lamp_table-1.0.0-debugsigned.aab`)

Verified in the APK: `com.broskier.lamp_table`, label Lamp Table, `versionName` 1.0.0 / `versionCode` 1, `minSdk` 24, `targetSdk` 36. Keep `compileSdk` at Flutter’s 36 — ignore plugin noise asking for `2147483647`.

## Do not

- Change `applicationId` after the first Play upload
- Commit `key.properties`, `*.jks`, or `*.keystore`
- Wire Firebase for this track
- Ship a store name before clearance (module id stays `run`)
- Upload a debug-signed bundle

## Version bumps

Edit `pubspec.yaml` only: `1.0.1+2` → name 1.0.1, code 2. Play requires `versionCode` to increase every upload.
