import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_options.dart';

/// The Firebase project to start with, or null to use the one built into the app.
///
/// Android reads google-services.json, so one file per build type decides the project and Google sign-in
/// always uses the same one: android/app/google-services.json (test project, debug builds) and
/// android/app/src/release/google-services.json (production, store builds). See docs/galaxy-store.md.
FirebaseOptions? firebaseOptionsForApp() {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) return null;
  return DefaultFirebaseOptions.currentPlatform;
}
