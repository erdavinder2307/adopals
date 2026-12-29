# Samsung Galaxy Store build — Adopals

The Galaxy Store APK is the normal Android release build. Adopals has no in-app purchase, subscription or paywall
code and no Play-only APIs (no Play Billing, in-app review, Play Integrity or Play Core), so it needs **no
`STORE=galaxy` define**: the free experience is the only one the app has.

## Build

```bash
fvm flutter build apk --release      # Flutter 3.44.6, the .fvmrc pin
# -> build/app/outputs/flutter-apk/app-release.apk
```

- Flutter 3.44.6 needs Gradle ≥ 8.7, so this branch moves the Android toolchain to Gradle 8.12, Android Gradle
  Plugin 8.7.3 and Kotlin 2.2.20, and keeps the two flags its migrator adds to `android/gradle.properties`
  (`android.builtInKotlin=false`, `android.newDsl=false`). Flutter warns that Gradle 8.14 / AGP 8.11.1 will be the
  minimum soon; the build works today.
- The app name on the launcher is now "Adopals" (was "adopals").

### Signing

`android/app/build.gradle` reads `android/key.properties` (keyAlias, keyPassword, storeFile, storePassword; ignored by
git). The release keystore exists since
9 November 2026 (alias `adopals`) and is kept outside git. Without `key.properties` the release build falls back to the debug key:
it builds, but that APK must not be uploaded (a Galaxy Store app can never change its signing key later).

Name the file for the store without dots or spaces: `adopals-build<N>.apk`. Samsung refuses other names.

Check the signer before uploading: `apksigner verify --print-certs app-release.apk` must not show `CN=Android Debug`.

### Firebase project

| Build | File | Project |
|---|---|---|
| debug, profile | `android/app/google-services.json` | `animalpedia-4f75b` (test) |
| release | `android/app/src/release/google-services.json` | `adopals-prod` (production, same as the iPhone app) |

The release file does not exist until the Android app is registered in `adopals-prod`. A signed release build
stops with a message while it is missing, so a store build can never use the test project.

1. In the Firebase console, project `adopals-prod`: add an Android app, package `com.solidevelectrosoft.adopals`.
2. Add the SHA-1 of the release key to it (Google sign-in fails without it):
   `keytool -list -v -keystore <adopals-release.jks> -alias adopals | grep SHA1`
3. Get the file: `firebase apps:sdkconfig ANDROID <app id> --project adopals-prod --out android/app/src/release/google-services.json`

Email sign-in does not depend on the SHA-1. Sign in with Apple is shown on iOS only.

## Version and SDK

| Item | Value | Source |
|------|-------|--------|
| versionName / versionCode | 1.0.0 / 1 (`version: 1.0.0+1`) | `pubspec.yaml`; bump there before each upload |
| applicationId | `com.solidevelectrosoft.adopals` | `android/app/build.gradle` |
| minSdk | 24 | Flutter 3.44.6 raises the configured 23 to 24 |
| targetSdk / compileSdk | 36 / 36 | Flutter 3.44.6 defaults |
| Size | 59.5 MB (universal APK) | 30 Oct build |

## Permissions (from the built APK, `aapt2 dump badging`)

| Permission | From | Why |
|------------|------|-----|
| `android.permission.INTERNET` | Firebase | sign-in, pet listings, adoption requests |
| `android.permission.ACCESS_NETWORK_STATE` | Firebase | connectivity checks |
| `com.google.android.providers.gsf.permission.READ_GSERVICES` | Google sign-in / Play services | Google account sign-in |
| `com.solidevelectrosoft.adopals.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` | AndroidX (generated) | internal, not shown to users |

No location, camera, contacts, SMS, storage, notification or advertising-ID permissions.

## Galaxy Store listing inputs

- Category: Lifestyle (pet adoption).
- Age rating: users publish pet listings and send adoption requests to each other (user-generated content and
  user-to-user contact; report and block come with the separate user-safety change). No ads, no location, no in-app purchases.
- Accounts are created in the app (email or Google).
