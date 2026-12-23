# "New version available" popup (Android)

When Galaxy Store has a newer version, the app says so and offers **Update** and **Later**. Update opens our Galaxy Store
page; the user updates there. The app never downloads or installs anything itself: Samsung's App Distribution Guide, 1.1.8,
says "Apps must not initiate or support automatic updates."

## The version file

`https://www.solidevelectrosoft.com/app-versions/com.solidevelectrosoft.adopals.json`

```json
{"package": "com.solidevelectrosoft.adopals", "galaxy": {"versionCode": 2, "versionName": "1.0.1"}}
```

**Raise the numbers only after the new version is live in Galaxy Store.** `versionCode` is the number after `+` in
`pubspec.yaml`, so every new version needs a higher one. While the file does not exist, no popup shows.

## When there is no popup

Offline, slower than 8 seconds, a wrong or missing file, the same or an older version, an app not installed by Galaxy
Store (installed by cable, or iPhone), or already answered today. The website is asked at most once an hour while the app
stays open.

It shows on the pet list only, for guests and signed-in users. While a pet page, a menu or a dialog is over the list, it
waits.

## Try it

A cable install has no installer name, so it never shows the popup. For a test install only:
`adb install -i com.sec.android.app.samsungapps app.apk`

## Code

`lib/app_update.dart` (check and store link), `lib/update_notice.dart` (popup), `AppUpdateInfo.kt` (what Android knows),
placed in `lib/screens/buyer_dashboard_screen.dart`. "Later" is remembered with `flutter_secure_storage`, which the app
already has. No new package and no new permission.
