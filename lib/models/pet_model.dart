import 'package:cloud_firestore/cloud_firestore.dart';

import 'pet_location.dart';

/// The website stores dates as Firestore timestamps; older documents hold text.
DateTime? _toDate(Object? value) => switch (value) {
      Timestamp() => value.toDate(),
      DateTime() => value,
      String() => DateTime.tryParse(value),
      _ => null,
    };

/// "3 years", "1 year", "5 months" or "Under 1 month"; null for a missing or future date.
String? petAge(DateTime? dob, {DateTime? now}) {
  if (dob == null) return null;
  final today = now ?? DateTime.now();
  if (dob.isAfter(today)) return null;
  var months = (today.year - dob.year) * 12 + today.month - dob.month;
  if (today.day < dob.day) months--;
  if (months < 1) return 'Under 1 month';
  if (months < 12) return months == 1 ? '1 month' : '$months months';
  final years = months ~/ 12;
  return years == 1 ? '1 year' : '$years years';
}

class AdoptionFeeBreakdown {
  final double careRecoveryFee;
  final double? vaccinationFee;
  final double? microchipFee;
  final double? supportFee;
  final double? foodAndCareFee;
  final double? groomingFee;
  final double? transportFee;
  final double? paperworkFee;
  final double? otherFee;
  final double? platformFee;
  final double totalFee;
  final bool isFree;

  AdoptionFeeBreakdown({
    required this.careRecoveryFee,
    this.vaccinationFee,
    this.microchipFee,
    this.supportFee,
    this.foodAndCareFee,
    this.groomingFee,
    this.transportFee,
    this.paperworkFee,
    this.otherFee,
    this.platformFee,
    required this.totalFee,
    required this.isFree,
  });

  /// The giver's own costs with the names the website shows, in its order (GIVER_FEE_FIELDS in pets-model.ts).
  Map<String, double> get giverCosts => {
        'Care & Recovery Fee': careRecoveryFee,
        'Vaccination Fee': vaccinationFee ?? 0,
        'Microchip Fee': microchipFee ?? 0,
        'Support Fee': supportFee ?? 0,
        'Food & Care Fee': foodAndCareFee ?? 0,
        'Grooming Fee': groomingFee ?? 0,
        'Transport Fee': transportFee ?? 0,
        'Paperwork Fee': paperworkFee ?? 0,
        'Other Fee': otherFee ?? 0,
      };

  /// What the adopter pays: the giver's own costs. Adopals takes no platform fee, but older listings still
  /// hold one inside totalFee. Same rule as the website (adoptionFeeTotal in pets-model.ts).
  double get giverTotal {
    if (isFree) return 0;
    final costs = giverCosts.values.fold<double>(0, (sum, cost) => sum + cost);
    if (costs > 0) return (costs * 100).round() / 100;
    final rest = totalFee - (platformFee ?? 0);
    return rest > 0 ? rest : 0;
  }

  factory AdoptionFeeBreakdown.fromMap(Map<String, dynamic> data) {
    double? toDouble(dynamic v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse(v.toString()));
    return AdoptionFeeBreakdown(
      careRecoveryFee: toDouble(data['careRecoveryFee']) ?? 0,
      vaccinationFee: toDouble(data['vaccinationFee']),
      microchipFee: toDouble(data['microchipFee']),
      supportFee: toDouble(data['supportFee']),
      foodAndCareFee: toDouble(data['foodAndCareFee']),
      groomingFee: toDouble(data['groomingFee']),
      transportFee: toDouble(data['transportFee']),
      paperworkFee: toDouble(data['paperworkFee']),
      otherFee: toDouble(data['otherFee']),
      platformFee: toDouble(data['platformFee']),
      totalFee: toDouble(data['totalFee']) ?? 0,
      isFree: data['isFree'] == true,
    );
  }
}

class PetModel {
  final String? estimateDeliveryTime;
  final String? customDeliveryTime;
  final List<dynamic>? favoriteBy;
  final double price;
  final int quantity;
  final String id;
  final String? name;
  final String? category;
  final String? breed;
  final String? vaccinationStatus;
  final String? purpose;
  final String? description;
  final String? saleOrAdoptionStatus;
  final String? owner;
  final String? gender;
  final String? location;
  final String? deliveryStatus;
  final List<String>? photos;
  final List<String>? thumbnails;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool isFavorite;
  final DateTime? dob;
  final String availabilityStatus;
  final String? createdBy;
  final bool? isVerified;
  final String? color;
  final String? size;
  final double? weightValue;
  final String? weightUnit;
  final String? temperament;
  final String? medicalHistory;
  final bool? microchipped;
  final bool? goodWithKids;
  final bool? goodWithOtherPets;
  final bool? spayedNeutered;
  final AdoptionFeeBreakdown? adoptionFee;

  PetModel({
    this.estimateDeliveryTime,
    this.customDeliveryTime,
    this.favoriteBy,
    required this.price,
    required this.quantity,
    required this.id,
    this.name,
    this.category,
    this.breed,
    this.vaccinationStatus,
    this.purpose,
    this.description,
    this.saleOrAdoptionStatus,
    this.owner,
    this.gender,
    this.location,
    this.deliveryStatus,
    this.photos,
    this.thumbnails,
    this.createdAt,
    this.updatedAt,
    this.isFavorite = false,
    this.dob,
    required this.availabilityStatus,
    this.createdBy,
    this.isVerified,
    this.color,
    this.size,
    this.weightValue,
    this.weightUnit,
    this.temperament,
    this.medicalHistory,
    this.microchipped,
    this.goodWithKids,
    this.goodWithOtherPets,
    this.spayedNeutered,
    this.adoptionFee,
  });

  /// A publicPets document (the signed-out projection written by the web repo's
  /// functions/public_pets.py: name, type, breed, dob, gender, location, photoUrl,
  /// thumbnailUrl, status, createdAt) as a PetModel.
  factory PetModel.fromPublicPet(Map<String, dynamic> data, String id) {
    return PetModel.fromMap({
      'name': data['name'],
      'category': data['type'],
      'breed': data['breed'],
      'gender': data['gender'],
      'location': data['location'],
      'dob': data['dob'],
      'createdAt': data['createdAt'],
      if (data['photoUrl'] != null) 'photos': [data['photoUrl']],
      if (data['thumbnailUrl'] != null) 'thumbnails': [data['thumbnailUrl']],
      'availabilityStatus': data['status'],
    }, id, favoritePetIds: const []);
  }

  /// [viewerId] is the signed-in user: only the pet giver (and [isAdmin]) keep the full address in [location],
  /// everyone else gets the city only.
  factory PetModel.fromMap(Map<String, dynamic> data, String id,
      {List<String>? favoritePetIds, String? viewerId, bool isAdmin = false}) {
    String? extractName(dynamic field) {
      if (field == null) return null;
      if (field is String) return field;
      if (field is Map && field['name'] != null) return field['name'].toString();
      if (field is Map && field['ref'] != null) return field['ref'].toString();
      // Firestore DocumentReference
      if (field.runtimeType.toString().contains('DocumentReference')) return field.toString();
      return field.toString();
    }
    return PetModel(
      estimateDeliveryTime: data['estimateDeliveryTime']?.toString(),
      customDeliveryTime: data['customDeliveryTime']?.toString(),
      favoriteBy: data['favoriteBy'] is List ? data['favoriteBy'] as List : [],
      price: (data['price'] is int)
          ? (data['price'] as int).toDouble()
          : (data['price'] is double)
              ? data['price'] as double
              : (data['price'] is String)
                  ? double.tryParse(data['price']) ?? 0.0
                  : 0.0,
      quantity: (data['quantity'] is int)
          ? data['quantity'] as int
          : (data['quantity'] is String)
              ? int.tryParse(data['quantity']) ?? 1
              : 1,
      id: id,
      name: data['name'],
      category: extractName(data['category']),
      breed: extractName(data['breed']),
      vaccinationStatus: data['vaccinationStatus'],
      purpose: data['purpose'],
      description: data['description'],
      saleOrAdoptionStatus: data['saleOrAdoptionStatus'],
      owner: data['owner'],
      gender: data['gender'],
      location: data['location'] == null
          ? null
          : petLocationFor(data['location'], createdBy: data['createdBy'] as String?, viewerId: viewerId, isAdmin: isAdmin),
      deliveryStatus: data['deliveryStatus'],
      photos: (data['photos'] as List?)?.map((e) => e.toString()).toList(),
      thumbnails: (data['thumbnails'] as List?)?.map((e) => e.toString()).toList(),
      createdAt: _toDate(data['createdAt']),
      updatedAt: _toDate(data['updatedAt']),
      isFavorite: favoritePetIds?.contains(id) ?? (data['isFavorite'] ?? false),
      dob: _toDate(data['dob']),
      availabilityStatus: data['availabilityStatus'] ?? '',
      createdBy: data['createdBy'],
      isVerified: data['isVerified'],
      color: data['color'],
      size: data['size'],
      weightValue: data['weightValue'] is num ? (data['weightValue'] as num).toDouble() : double.tryParse(data['weightValue']?.toString() ?? ''),
      weightUnit: data['weightUnit'],
      temperament: data['temperament'],
      medicalHistory: data['medicalHistory'],
      microchipped: data['microchipped'] is bool ? data['microchipped'] : null,
      goodWithKids: data['goodWithKids'] is bool ? data['goodWithKids'] : null,
      goodWithOtherPets: data['goodWithOtherPets'] is bool ? data['goodWithOtherPets'] : null,
      spayedNeutered: data['spayedNeutered'] is bool ? data['spayedNeutered'] : null,
      adoptionFee: data['adoptionFee'] is Map ? AdoptionFeeBreakdown.fromMap(Map<String, dynamic>.from(data['adoptionFee'])) : null,
    );
  }

  /// The location as [viewerId] may see it: the full address for the pet giver (and admins), the city only for
  /// everyone else, and an empty string when there is no city.
  String locationFor({String? viewerId, bool isAdmin = false}) =>
      petLocationFor(location, createdBy: createdBy, viewerId: viewerId, isAdmin: isAdmin);

  Map<String, dynamic> toJson() {
    return {
      'estimateDeliveryTime': estimateDeliveryTime,
      'customDeliveryTime': customDeliveryTime,
      'favoriteBy': favoriteBy,
      'price': price,
      'quantity': quantity,
      'id': id,
      'name': name,
      'category': category?.toString(),
      'breed': breed?.toString(),
      'vaccinationStatus': vaccinationStatus,
      'purpose': purpose,
      'description': description,
      'saleOrAdoptionStatus': saleOrAdoptionStatus,
      'owner': owner,
      'gender': gender,
      'location': location,
      'deliveryStatus': deliveryStatus,
      'photos': photos,
      'thumbnails': thumbnails,
      'createdAt': createdAt?.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
      'isFavorite': isFavorite,
      'dob': dob?.toIso8601String(),
      'availabilityStatus': availabilityStatus,
      'createdBy': createdBy,
      'isVerified': isVerified,
      'color': color,
      'size': size,
      'weightValue': weightValue,
      'weightUnit': weightUnit,
      'temperament': temperament,
      'medicalHistory': medicalHistory,
      'microchipped': microchipped,
      'goodWithKids': goodWithKids,
      'goodWithOtherPets': goodWithOtherPets,
      'spayedNeutered': spayedNeutered,
    };
  }

  Map<String, dynamic> toMap() {
    return toJson();
  }

  String? get age => petAge(dob);
}
