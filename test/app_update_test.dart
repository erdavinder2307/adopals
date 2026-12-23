import 'dart:async';
import 'dart:io';

import 'package:adopals/app_update.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

const _package = 'com.solidevelectrosoft.adopals';
const _galaxy = 'com.sec.android.app.samsungapps';

String _file({Object? code = 4, Object? name = '1.1.0', String package = _package}) =>
    '{"package":"$package","galaxy":{"versionCode":${code is String ? '"$code"' : code},'
    '"versionName":${name is String ? '"$name"' : name}}}';

void main() {
  late DateTime now;
  late List<Uri> fetched;
  late List<String> opened;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    now = DateTime(2026, 12, 23, 10);
    fetched = [];
    opened = [];
  });

  AppUpdate updater({
    String? body,
    Object? fetchError,
    String? installer = _galaxy,
    int installedCode = 3,
    Future<InstalledApp?> Function()? readInstalled,
    Future<String?> Function(Uri)? fetch,
    Set<String> failingSchemes = const {},
  }) =>
      AppUpdate(
        readInstalled: readInstalled ??
            () async => InstalledApp(
                package: _package,
                versionCode: installedCode,
                versionName: '1.0.0',
                installer: installer),
        fetch: fetch ??
            (uri) async {
              fetched.add(uri);
              if (fetchError != null) throw fetchError;
              return body ?? _file();
            },
        openLink: (link) async {
          opened.add(link);
          if (failingSchemes.contains(link.split(':').first)) {
            throw PlatformException(code: 'ACTIVITY_NOT_FOUND');
          }
          return true;
        },
        now: () => now,
      );

  group('finds an update', () {
    test('when the file names a higher version code', () async {
      final found = await updater().check();
      expect(found?.newVersion, '1.1.0');
      expect(found?.installedVersion, '1.0.0');
      expect(fetched.single.toString(),
          'https://www.solidevelectrosoft.com/app-versions/com.solidevelectrosoft.adopals.json');
    });

    test('but not for the same or an older version code', () async {
      expect(await updater(installedCode: 4).check(), isNull);
      expect(await updater(installedCode: 5).check(), isNull);
    });
  });

  group('stays silent', () {
    test('and asks nothing when the app did not come from Galaxy Store', () async {
      for (final installer in [null, '', 'com.android.vending', 'com.other']) {
        expect(await updater(installer: installer).check(), isNull);
      }
      expect(fetched, isEmpty);
    });

    test('when the phone part does not answer', () async {
      expect(await updater(readInstalled: () async => null).check(), isNull);
      expect(
          await updater(readInstalled: () async => throw MissingPluginException())
              .check(),
          isNull);
    });

    test('when offline or the server fails', () async {
      expect(await updater(fetchError: const SocketException('off')).check(), isNull);
      expect(await updater(fetch: (_) async => null).check(), isNull);
    });

    test('when the file is wrong', () async {
      for (final bad in [
        '',
        '<!doctype html><html></html>', // what the website answers for a missing file
        '[]',
        '{}',
        '{"package":"$_package"}',
        '{"package":"$_package","galaxy":[]}',
        _file(package: 'com.other.app'),
        _file(code: '4'),
        _file(code: 4.5),
        _file(code: null),
        _file(name: null),
        _file(name: ''),
        _file(name: 'Call us now to win'),
      ]) {
        expect(await updater(body: bad).check(), isNull, reason: bad);
      }
    });

    test('when the server is too slow', () async {
      final slow = updater(fetch: (_) => Completer<String?>().future);
      expect(await slow.check(timeout: const Duration(milliseconds: 20)), isNull);
    });
  });

  test('reads what AppUpdateInfo.kt sends', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('solidev/app_update');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => {
          'package': _package,
          'versionCode': 3,
          'versionName': '1.0.0',
          'installer': _galaxy,
        });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final found = await AppUpdate(fetch: (_) async => _file(), now: () => now).check();
    expect(found?.newVersion, '1.1.0');
  });

  test('does nothing on iPhone, where AppUpdateInfo.kt does not exist', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final update = AppUpdate(
      fetch: (uri) async {
        fetched.add(uri);
        return _file();
      },
      now: () => now,
    );
    expect(await update.check(), isNull);
    expect(fetched, isEmpty);
  });

  group('does not nag', () {
    test('quiet for the rest of the day, back the next day', () async {
      await updater().stayQuietToday();
      now = DateTime(2026, 12, 23, 23, 59);
      expect(await updater().check(), isNull);
      expect(fetched, isEmpty);
      now = DateTime(2026, 12, 24, 0, 1);
      expect(await updater().check(), isNotNull);
    });

    test('the quiet day is remembered after an app restart', () async {
      await updater().stayQuietToday();
      expect(await updater().check(), isNull);
      expect(fetched, isEmpty);
    });

    test('storage that cannot be read: still finds the update, still quiet after Later', () async {
      const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
      TestWidgetsFlutterBinding.ensureInitialized();
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      FlutterSecureStoragePlatform.instance = MethodChannelFlutterSecureStorage();
      messenger.setMockMethodCallHandler(
          channel, (_) async => throw PlatformException(code: 'KEYSTORE'));
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final one = updater();
      expect(await one.check(), isNotNull);
      await one.stayQuietToday();
      now = now.add(const Duration(hours: 2));
      expect(await one.check(), isNull);
    });

    test('asks the website at most once an hour', () async {
      final one = updater(installedCode: 4);
      await one.check();
      now = now.add(const Duration(minutes: 59));
      await one.check();
      expect(fetched, hasLength(1));
      now = now.add(const Duration(minutes: 2));
      await one.check();
      expect(fetched, hasLength(2));
    });

    test('a clock that was set back does not stop the check', () async {
      final one = updater(installedCode: 4);
      await one.check();
      now = now.subtract(const Duration(days: 3));
      await one.check();
      expect(fetched, hasLength(2));
    });
  });

  group('Update', () {
    test('opens our page in the Galaxy Store app', () async {
      expect(await updater().openStore(), isTrue);
      expect(opened.single, 'samsungapps://ProductDetail/$_package');
    });

    test('asks AppUpdateInfo.kt to open the link', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('solidev/app_update');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final asked = <Object?>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'openLink') {
          asked.add(call.arguments);
          return (call.arguments as String).startsWith('https:');
        }
        return {
          'package': _package,
          'versionCode': 3,
          'versionName': '1.0.0',
          'installer': _galaxy,
        };
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      expect(await AppUpdate().openStore(), isTrue);
      expect(asked, [
        'samsungapps://ProductDetail/$_package',
        'https://galaxystore.samsung.com/detail/$_package',
      ]);
    });

    test('falls back to the Galaxy Store website', () async {
      expect(await updater(failingSchemes: {'samsungapps'}).openStore(), isTrue);
      expect(opened.last,
          'https://galaxystore.samsung.com/detail/$_package');
    });

    test('says so when neither opens', () async {
      expect(await updater(failingSchemes: {'samsungapps', 'https'}).openStore(),
          isFalse);
    });
  });

  group('reading the file over the network', () {
    late HttpServer server;
    late void Function(HttpRequest) answer;
    setUp(() async {
      HttpOverrides.global = null;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((r) => answer(r));
    });
    tearDown(() => server.close(force: true));
    Uri url() => Uri.parse('http://127.0.0.1:${server.port}/a.json');

    test('gives the text, and sends no sign-in token', () async {
      String? auth;
      answer = (r) {
        auth = r.headers.value('authorization');
        r.response
          ..write(_file())
          ..close();
      };
      expect(await fetchVersionFile(url()), _file());
      expect(auth, isNull);
    });

    test('an error page, a redirect and a huge file give nothing', () async {
      answer = (r) => (r.response..statusCode = 500).close();
      expect(await fetchVersionFile(url()), isNull);
      answer = (r) => r.response.redirect(Uri.parse('https://example.com/'));
      expect(await fetchVersionFile(url()), isNull);
      answer = (r) {
        r.response
          ..write('x' * 200000)
          ..close();
      };
      expect(await fetchVersionFile(url()), isNull);
    });
  });
}
