import 'package:adopals/models/pet_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 23);

  test('age is in years, or in months for a young pet', () {
    expect(petAge(DateTime(2023, 12, 23), now: today), '3 years');
    expect(petAge(DateTime(2023, 12, 24), now: today), '2 years');
    expect(petAge(DateTime(2025, 12, 1), now: today), '1 year');
    expect(petAge(DateTime(2026, 7, 20), now: today), '5 months');
    expect(petAge(DateTime(2026, 11, 20), now: today), '1 month');
    expect(petAge(DateTime(2026, 12, 1), now: today), 'Under 1 month');
  });

  test('a missing or future birth date gives no age', () {
    expect(petAge(null, now: today), isNull);
    expect(petAge(DateTime(2027), now: today), isNull);
  });

  test('dates are read as the website stores them (timestamp) and as text', () {
    final born = DateTime(2020, 5, 4);
    expect(PetModel.fromMap({'dob': Timestamp.fromDate(born)}, 'a').dob, born);
    expect(PetModel.fromMap({'dob': born.toIso8601String()}, 'b').dob, born);
    expect(PetModel.fromMap({'dob': 'not a date'}, 'c').dob, isNull);
    expect(PetModel.fromPublicPet({'dob': Timestamp.fromDate(born)}, 'd').age, isNotNull);
  });
}
