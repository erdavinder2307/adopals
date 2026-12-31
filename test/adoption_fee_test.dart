import 'package:adopals/adoption_request_service.dart';
import 'package:adopals/models/pet_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  double total(Map<String, dynamic> fee) => AdoptionFeeBreakdown.fromMap(fee).giverTotal;

  test('the total is the sum of the giver costs, without the old platform fee', () {
    expect(total({'careRecoveryFee': 1000, 'vaccinationFee': 500, 'platformFee': 150, 'totalFee': 1650}), 1500);
    expect(total({'careRecoveryFee': 0.1, 'otherFee': '0.2'}), 0.3);
  });

  test('all nine costs of the website count and have a name', () {
    const fields = [
      'careRecoveryFee', 'vaccinationFee', 'microchipFee', 'supportFee', 'foodAndCareFee',
      'groomingFee', 'transportFee', 'paperworkFee', 'otherFee',
    ];
    for (final field in fields) {
      expect(total({field: 250, 'totalFee': 999}), 250, reason: field);
    }
    final all = AdoptionFeeBreakdown.fromMap({for (final (i, field) in fields.indexed) field: 1 << i});
    expect(all.giverTotal, 511);
    expect(all.giverCosts.values, [1, 2, 4, 8, 16, 32, 64, 128, 256]);
    expect(all.giverCosts.keys, containsAll(['Food & Care Fee', 'Transport Fee', 'Paperwork Fee']));
  });

  test('a listing with only a total loses the platform fee and never goes below zero', () {
    expect(total({'platformFee': 100, 'totalFee': 1100}), 1000);
    expect(total({'platformFee': 100, 'totalFee': 50}), 0);
  });

  test('a free pet costs nothing', () {
    expect(total({'isFree': true, 'careRecoveryFee': 400, 'totalFee': 440}), 0);
  });

  test('the adoption request carries the same amount', () {
    final pet = PetModel.fromMap({
      'name': 'Example',
      'price': 1650,
      'adoptionFee': {'careRecoveryFee': 1500, 'platformFee': 150, 'totalFee': 1650},
    }, 'pet1');
    final order = buildAdoptionOrderPayload(
      pet: pet, giverId: 'g', giverName: 'G', applicantId: 'a', applicantName: 'A',
      applicantEmail: 'a@example.com', message: 'Hi', orderId: 'o', createdAt: 0,
    );
    expect(order['totalAmount'], 1500);
  });
}
