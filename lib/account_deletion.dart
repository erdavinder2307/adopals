import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Shown before the account is deleted and on the profile page. The app deletes the user's own records; the
/// server removes the rest (chats, reviews, the name on adoption requests) when the account is gone.
const String accountDeletionText =
    'This permanently deletes your account, profile, saved addresses, favorites, the pets you listed, '
    'your chats, reviews and feedback. This cannot be undone and can take a few minutes. '
    'Adoption requests you sent stay on record for the pet giver, without your name, contact details and message.';

/// Collections with one document per record that the user may delete, and the field that holds the user's id.
/// A pet giver's listings go too: without an owner nobody would answer a request for them.
const Map<String, String> userRecordCollections = {
  'pets': 'createdBy',
  'favorites': 'userId',
  'recently-viewed-pets': 'userId',
  'addresses': 'userId',
  'events': 'userId',
};

/// Collections with one document per user, stored under the user's id. `users` is last: the rules look the
/// user up there while the other records are deleted.
const List<String> userDocumentCollections = ['carts', 'savedForAdoption', 'users'];

/// Firestore accepts at most 500 writes in one batch.
const int _batchSize = 400;

Future<void> deleteUserRecords(String uid, {FirebaseFirestore? firestore}) async {
  final db = firestore ?? FirebaseFirestore.instance;
  for (final MapEntry(key: name, value: ownerField) in userRecordCollections.entries) {
    final docs = (await db.collection(name).where(ownerField, isEqualTo: uid).get()).docs;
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

/// The photo links in a `users` document: the adopter's and the pet giver's.
Set<String> profilePhotoUrls(Map<String, dynamic>? user) => {
      for (final field in const [
        'buyerImage', 'buyerImageThumbnail', 'buyerCoverImage',
        'sellerImage', 'sellerImageThumbnail', 'sellerCoverImage',
      ])
        if (user?[field] case final String url when url.isNotEmpty) url,
    };

/// The photo links in a `pets` document.
Set<String> listingPhotoUrls(Map<String, dynamic> pet) => {
      for (final field in const ['photos', 'thumbnails'])
        if (pet[field] case final List<dynamic> urls) ...urls.whereType<String>().where((url) => url.isNotEmpty),
    };

/// Deletes each photo. One that fails is logged and does not keep the account.
Future<void> deletePhotos(Iterable<String> urls, Future<void> Function(String url) delete) async {
  for (final url in urls) {
    try {
      await delete(url);
    } catch (e) {
      debugPrint('Could not delete a profile photo: $e');
    }
  }
}

/// How the user signs in again before the deletion. Apple comes first when it is linked, because its token
/// must be revoked, but only where the app offers Sign in with Apple.
String reauthProvider(Iterable<String> linkedProviders, {required bool canUseApple}) {
  if (canUseApple && linkedProviders.contains('apple.com')) return 'apple.com';
  return linkedProviders.firstWhere((id) => id != 'apple.com',
      orElse: () => linkedProviders.isEmpty ? 'password' : linkedProviders.first);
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
