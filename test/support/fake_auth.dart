// ignore_for_file: depend_on_referenced_packages
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';

/// Firebase Auth for widget tests, signed out unless [user] is set: no network, no native code.
class FakeAuth extends FirebaseAuthPlatform {
  FakeAuth() : super();

  final List<String> createdAccounts = [];

  UserPlatform? user;

  /// When set, creating an account fails with this error.
  FirebaseAuthException? createError;

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseAuthPlatform setInitialValues({dynamic currentUser, String? languageCode}) => this;

  @override
  UserPlatform? get currentUser => user;

  @override
  Future<UserCredentialPlatform> createUserWithEmailAndPassword(String email, String password) async {
    final error = createError;
    if (error != null) throw error;
    createdAccounts.add(email);
    return FakeCredential(this);
  }
}

class FakeCredential extends UserCredentialPlatform {
  FakeCredential(FirebaseAuthPlatform auth) : super(auth: auth);
}

class _FakeMultiFactor extends MultiFactorPlatform {
  _FakeMultiFactor(super.auth);
}

class FakeUser extends UserPlatform {
  FakeUser(FirebaseAuthPlatform auth)
      : super(
          auth,
          _FakeMultiFactor(auth),
          InternalUserDetails(
            userInfo: InternalUserInfo(uid: 'adopter', isAnonymous: false, isEmailVerified: true),
            providerData: [],
          ),
        );
}

/// Sets up Firebase for a widget test and returns the auth to control it with.
Future<FakeAuth> setUpFakeAuth() async {
  setupFirebaseCoreMocks();
  if (Firebase.apps.isEmpty) await Firebase.initializeApp();
  final auth = FakeAuth();
  FirebaseAuthPlatform.instance = auth;
  return auth;
}
