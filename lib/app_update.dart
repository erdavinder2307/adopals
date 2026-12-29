import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// Shared by our Flutter apps. To add it to another app, see docs/update-notice.md.

/// Folder with one small file per app that names the newest version in Galaxy
/// Store. Raise a number there only after that version is live in the store.
const _versionFiles = 'https://www.solidevelectrosoft.com/app-versions';

/// Galaxy Store's own package name: Android reports it as the installer.
const _galaxyStore = 'com.sec.android.app.samsungapps';

const _channel = MethodChannel('solidev/app_update');

const _maxFileBytes = 10 * 1024;
const _quietDayKey = 'update_notice_quiet_day';

// Already in the app for sign-in; used here so that no new package is needed.
const _storage = FlutterSecureStorage();

/// What Android knows about this installed app.
class InstalledApp {
  final String package;
  final int versionCode;
  final String versionName;

  /// The app that installed this one, or null (for example installed by cable).
  final String? installer;

  const InstalledApp({
    required this.package,
    required this.versionCode,
    required this.versionName,
    required this.installer,
  });
}

class NewVersion {
  final String installedVersion;
  final String newVersion;
  const NewVersion({required this.installedVersion, required this.newVersion});
}

/// Finds out if Galaxy Store has a newer version of this app, and opens its
/// page there. It never downloads or installs anything: Galaxy Store does not
/// allow that (App Distribution Guide 1.1.8).
///
/// Anything unexpected means "no update", so a broken check can never disturb
/// the user.
class AppUpdate {
  AppUpdate({
    Future<InstalledApp?> Function()? readInstalled,
    Future<String?> Function(Uri)? fetch,
    Future<bool> Function(String)? openLink,
    DateTime Function()? now,
  })  : _readInstalled = readInstalled ?? _readFromAndroid,
        _fetch = fetch ?? fetchVersionFile,
        _openLink = openLink ?? _openOutside,
        _now = now ?? DateTime.now;

  final Future<InstalledApp?> Function() _readInstalled;
  final Future<String?> Function(Uri) _fetch;
  final Future<bool> Function(String) _openLink;
  final DateTime Function() _now;

  DateTime? _lastAsked;
  String? _quietDay;

  /// The newer version, or null when there is nothing to tell the user.
  Future<NewVersion?> check({Duration timeout = const Duration(seconds: 8)}) async {
    try {
      final app = await _readInstalled();
      if (app == null || app.installer != _galaxyStore) return null;

      final now = _now();
      if (await _isQuiet(_day(now))) return null;

      final last = _lastAsked;
      if (last != null &&
          !now.isBefore(last) &&
          now.difference(last) < const Duration(hours: 1)) {
        return null;
      }
      _lastAsked = now;

      final text = await _fetch(Uri.parse('$_versionFiles/${app.package}.json'))
          .timeout(timeout);
      return text == null ? null : _newer(text, app);
    } catch (_) {
      return null;
    }
  }

  /// No popup for the rest of this calendar day.
  Future<void> stayQuietToday() async {
    final today = _day(_now());
    _quietDay = today;
    try {
      await _storage.write(key: _quietDayKey, value: today);
    } catch (_) {
      // Not saved: at worst the popup comes back after an app restart.
    }
  }

  Future<bool> _isQuiet(String today) async {
    if (_quietDay == today) return true;
    try {
      return await _storage.read(key: _quietDayKey) == today;
    } catch (_) {
      return false; // Storage that cannot be read must not end the popup for good.
    }
  }

  /// Opens this app's page in Galaxy Store. False when nothing could open it.
  Future<bool> openStore() async {
    final InstalledApp? app;
    try {
      app = await _readInstalled();
    } catch (_) {
      return false;
    }
    if (app == null) return false;
    // Links stay text: a Dart Uri would turn "ProductDetail" into lower case, and
    // Android compares that part letter for letter.
    for (final link in [
      'samsungapps://ProductDetail/${app.package}',
      'https://galaxystore.samsung.com/detail/${app.package}',
    ]) {
      try {
        if (await _openLink(link)) return true;
      } catch (_) {
        // Nothing on this phone opens this link: try the next one.
      }
    }
    return false;
  }

  static NewVersion? _newer(String text, InstalledApp app) {
    final file = jsonDecode(text);
    if (file is! Map || file['package'] != app.package) return null;
    final galaxy = file['galaxy'];
    if (galaxy is! Map) return null;
    final code = galaxy['versionCode'];
    final name = galaxy['versionName'];
    if (code is! int || code <= app.versionCode) return null;
    if (name is! String || !RegExp(r'^\d[\w.+-]{0,19}$').hasMatch(name)) return null;
    return NewVersion(installedVersion: app.versionName, newVersion: name);
  }

  static String _day(DateTime t) => '${t.year}-${t.month}-${t.day}';
}

/// Reads the version file. No sign-in token is sent. Null for anything but a
/// small, normal answer.
Future<String?> fetchVersionFile(Uri url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
  try {
    final request = await client.getUrl(url);
    request.followRedirects = false;
    final answer = await request.close();
    if (answer.statusCode != HttpStatus.ok) return null;
    final bytes = <int>[];
    await for (final part in answer.timeout(const Duration(seconds: 5))) {
      bytes.addAll(part);
      if (bytes.length > _maxFileBytes) return null;
    }
    return utf8.decode(bytes);
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}

/// Answered by AppUpdateInfo.kt. Only Android has it, so on iPhone this throws
/// and the check stays silent.
Future<InstalledApp?> _readFromAndroid() async {
  final info = await _channel.invokeMapMethod<String, Object?>('installedApp');
  if (info == null) return null;
  return InstalledApp(
    package: info['package'] as String,
    versionCode: info['versionCode'] as int,
    versionName: info['versionName'] as String,
    installer: info['installer'] as String?,
  );
}

Future<bool> _openOutside(String link) async =>
    await _channel.invokeMethod<bool>('openLink', link) ?? false;
