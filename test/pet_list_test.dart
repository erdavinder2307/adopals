import 'package:adopals/models/pet_model.dart';
import 'package:adopals/pet_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

PetModel pet(String id, {String availability = '', String? adoption}) =>
    PetModel.fromMap({'availabilityStatus': availability, 'saleOrAdoptionStatus': adoption}, id);

void main() {
  test('adopted, sold and out of stock pets are not listed', () {
    final pets = [
      pet('open', availability: 'Available', adoption: 'Adoption'),
      pet('no-status'),
      pet('pending', availability: 'Pending Adoption', adoption: 'Under Review'),
      pet('adopted', availability: 'Adopted'),
      pet('adopted-2', availability: 'Available', adoption: ' adopted '),
      pet('sold', availability: 'SOLD'),
      pet('out', availability: 'Out of Stock'),
    ];
    expect(availablePets(pets).map((p) => p.id), ['open', 'no-status', 'pending']);
  });

  test('an empty answer from the offline cache counts as a failed load', () {
    expect(() => checkPetsLoaded(isEmpty: true, isFromCache: true), throwsStateError);
    checkPetsLoaded(isEmpty: true, isFromCache: false);
    checkPetsLoaded(isEmpty: false, isFromCache: true);
  });

  test('each empty list says why it is empty', () {
    String message({bool failed = false, bool searching = false, bool favorites = false, bool signedIn = true}) =>
        petListMessage(loadFailed: failed, searching: searching, favorites: favorites, signedIn: signedIn);

    expect(message(failed: true, searching: true, favorites: true), contains('Could not load'));
    expect(message(searching: true), 'No pets match your search.');
    expect(message(favorites: true), 'You have not saved any pets yet.');
    expect(message(favorites: true, signedIn: false), contains('Sign in'));
    expect(message(), contains('No pets are listed'));
    expect(message(signedIn: false), contains('Sign in to see all pets'));
  });

  testWidgets('Try again shows only after a failed load', (tester) async {
    var retries = 0;
    await tester.pumpWidget(MaterialApp(home: PetListMessage(text: 'Failed', onRetry: () => retries++)));
    await tester.tap(find.text('Try again'));
    expect(retries, 1);

    await tester.pumpWidget(const MaterialApp(home: PetListMessage(text: 'Empty')));
    expect(find.text('Try again'), findsNothing);
  });
}
