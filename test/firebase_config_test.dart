import 'package:adopals/firebase_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('Android uses the project built in from google-services.json', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(firebaseOptionsForApp(), isNull);
  });

  test('iPhone keeps the production project', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(firebaseOptionsForApp()?.projectId, 'adopals-prod');
  });
}
