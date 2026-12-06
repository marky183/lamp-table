# Android signing

Release builds install as updates only when they share this upload certificate. The keystore and its passwords stay off the repo.

## Local file

`android/key.properties` is gitignored. Copy `android/key.properties.example` and fill the four values. `storeFile` is relative to `android/` unless it is an absolute path. The JKS itself stays outside the tree (or anywhere else that `*.jks` / `*.keystore` ignore rules cover).

```
storePassword=…
keyPassword=…
keyAlias=…
storeFile=/absolute/path/lamp-table-upload.jks
```

`android/app/build.gradle.kts` reads that file into the `release` signingConfig.

## Environment

When `android/key.properties` is absent, the same four values can come from the environment:

| Property | Variable |
|---|---|
| store file | `LAMP_KEYSTORE_PATH` |
| store password | `LAMP_KEYSTORE_PASSWORD` |
| key alias | `LAMP_KEY_ALIAS` |
| key password | `LAMP_KEY_PASSWORD` |

## Fallback

If neither the properties file nor those variables point at a readable keystore, `flutter build apk --release` debug-signs. That APK sideloads, and it will not update an install signed with the upload key. Do not upload a debug-signed APK or AAB to Play.

Never commit `key.properties`, a `.jks`, a `.keystore`, or a signing bundle.
