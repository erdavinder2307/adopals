import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Shown before the account is deleted and on the profile page. Adoption requests are written for the
/// giver as well and only the server can remove them, so the text says how to ask for that.
const String accountDeletionText =
    'This permanently deletes your account, profile, saved addresses and favorites. This cannot be undone. '
    'To have adoption requests you already sent removed too, write to admin@solidevelectrosoft.com.';

/// Collections with one document per record and a `userId` field that the user may delete.
const List<String> userRecordCollections = ['favorites', 'recently-viewed-pets', 'addresses', 'events'];

/// Collections with one document per user, stored under the user's id. `users` is last: the rules look the
/// user up there while the other records are deleted.
const List<String> userDocumentCollections = ['carts', 'savedForAdoption', 'users'];

/// Firestore accepts at most 500 writes in one batch.
const int _batchSize = 400;

Future<void> deleteUserRecords(String uid, {FirebaseFirestore? firestore}) async {
  final db = firestore ?? FirebaseFirestore.instance;
  for (final name in userRecordCollections) {
    final docs = (await db.collection(name).where('userId', isEqualTo: uid).get()).docs;
    for (var i = 0; i < docs.length; i += _batchSize) {
      final batch = db.batch();
      for (final doc in docs.skip(i).take(_batchSize)) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }
  final batch = db.batch();
  for (final name in userDocumentCollections) {
    batch.delete(db.collection(name).doc(uid));
  }
  await batch.commit();
}

/// Deletes an account after the user signed in again: Apple's token first (only for Sign in with Apple), then
/// the records, then the sign-in account.
///
/// Apple asks apps to revoke the token. When that fails the account is still deleted: the user can remove the
/// app under Settings > Apple Account > Sign in with Apple.
Future<void> deleteAccount({
  required String? appleAuthorizationCode,
  required Future<void> Function(String code) revokeAppleToken,
  required Future<void> Function() deleteRecords,
  required Future<void> Function() deleteSignIn,
}) async {
  if (appleAuthorizationCode != null && appleAuthorizationCode.isNotEmpty) {
    try {
      await revokeAppleToken(appleAuthorizationCode);
    } catch (e) {
      debugPrint('Could not revoke the Apple token: $e');
    }
  }
  await deleteRecords();
  await deleteSignIn();
}
