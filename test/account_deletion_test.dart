import 'package:adopals/account_deletion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<String> steps;
  setUp(() => steps = []);

  Future<void> run({String? code, bool revokeFails = false, bool recordsFail = false}) => deleteAccount(
        appleAuthorizationCode: code,
        revokeAppleToken: (c) async {
          steps.add('revoke $c');
          if (revokeFails) throw StateError('Apple refused');
        },
        deleteRecords: () async {
          steps.add('records');
          if (recordsFail) throw StateError('offline');
        },
        deleteSignIn: () async => steps.add('sign-in'),
      );

  test('an Apple account revokes the token before anything is deleted', () async {
    await run(code: 'example-code');
    expect(steps, ['revoke example-code', 'records', 'sign-in']);
  });

  test('other accounts have no token to revoke', () async {
    await run();
    expect(steps, ['records', 'sign-in']);
  });

  test('a failed revocation does not keep the account', () async {
    await run(code: 'example-code', revokeFails: true);
    expect(steps, ['revoke example-code', 'records', 'sign-in']);
  });

  test('the sign-in account stays when the records could not be deleted, so the user can try again', () async {
    await expectLater(run(recordsFail: true), throwsStateError);
    expect(steps, ['records']);
  });

  test('Apple is used to sign in again whenever it is linked and offered', () {
    expect(reauthProvider(['google.com', 'apple.com'], canUseApple: true), 'apple.com');
    expect(reauthProvider(['apple.com', 'google.com'], canUseApple: false), 'google.com');
    expect(reauthProvider(['google.com'], canUseApple: true), 'google.com');
    expect(reauthProvider([], canUseApple: true), 'password');
  });

  test('all profile photos are deleted, and one that fails does not stop the others', () async {
    final urls = profilePhotoUrls({
      'name': 'Example',
      'buyerImage': 'a', 'buyerImageThumbnail': 'b', 'buyerCoverImage': '',
      'sellerImage': 'a', 'sellerImageThumbnail': null, 'sellerCoverImage': 'c',
    });
    expect(urls, ['a', 'b', 'c']);
    expect(profilePhotoUrls(null), isEmpty);

    final deleted = <String>[];
    await deletePhotos(urls, (url) async {
      if (url == 'a') throw StateError('refused');
      deleted.add(url);
    });
    expect(deleted, ['b', 'c']);
  });

  test('the photos of a listing are found, whatever else the lists hold', () {
    expect(listingPhotoUrls({'photos': ['a', '', null], 'thumbnails': ['b', 'a']}), {'a', 'b'});
    expect(listingPhotoUrls({'photos': 'not a list'}), isEmpty);
  });

  test("a pet giver's listings are deleted by their owner field", () {
    expect(userRecordCollections['pets'], 'createdBy');
  });

  test('the user document is deleted after the other records', () {
    expect(userDocumentCollections.last, 'users');
  });
}
