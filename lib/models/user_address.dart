import 'package:cloud_firestore/cloud_firestore.dart';

/// Persistent delivery address stored at `users/{uid}/addresses/{addressId}`.
class UserAddress {
  final String id;
  final String addressType; // 'Home', 'Studio', 'Work', 'Other'
  final String recipientName;
  final String phone;
  final String streetAddress;
  final String area;
  final String city;
  final String postalCode;
  final String floorNumber;
  final bool isDefault;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UserAddress({
    required this.id,
    required this.addressType,
    required this.recipientName,
    required this.phone,
    required this.streetAddress,
    this.area = '',
    required this.city,
    this.postalCode = '',
    this.floorNumber = '',
    this.isDefault = false,
    this.createdAt,
    this.updatedAt,
  });

  static const List<String> addressTypes = [
    'Home',
    'Studio',
    'Work',
    'Other',
  ];

  static DateTime? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  factory UserAddress.fromMap(Map<String, dynamic> map, {required String id}) {
    final rawType = (map['addressType'] as String?)?.trim() ??
        (map['label'] as String?)?.trim() ??
        'Home';
    final resolvedType =
        addressTypes.contains(rawType) ? rawType : 'Other';

    return UserAddress(
      id: id,
      addressType: resolvedType,
      recipientName: (map['recipientName'] as String?)?.trim() ?? '',
      phone: (map['phone'] as String?)?.trim() ?? '',
      streetAddress: (map['streetAddress'] as String?)?.trim() ?? '',
      area: (map['area'] as String?)?.trim() ?? '',
      city: (map['city'] as String?)?.trim() ?? '',
      postalCode: (map['postalCode'] as String?)?.trim() ?? '',
      floorNumber: (map['floorNumber'] as String?)?.trim() ?? '',
      isDefault: map['isDefault'] == true,
      createdAt: _parseTimestamp(map['createdAt']),
      updatedAt: _parseTimestamp(map['updatedAt']),
    );
  }

  Map<String, dynamic> toCreateMap({bool useServerTimestamp = true}) {
    final ts = useServerTimestamp
        ? FieldValue.serverTimestamp()
        : DateTime.now().toIso8601String();
    return <String, dynamic>{
      'addressType': addressType.trim(),
      'recipientName': recipientName.trim(),
      'phone': phone.trim(),
      'streetAddress': streetAddress.trim(),
      'area': area.trim(),
      'city': city.trim(),
      'postalCode': postalCode.trim(),
      'floorNumber': floorNumber.trim(),
      'isDefault': isDefault,
      'createdAt': ts,
      'updatedAt': ts,
    };
  }

  Map<String, dynamic> toUpdateMap({bool useServerTimestamp = true}) {
    return <String, dynamic>{
      'addressType': addressType.trim(),
      'recipientName': recipientName.trim(),
      'phone': phone.trim(),
      'streetAddress': streetAddress.trim(),
      'area': area.trim(),
      'city': city.trim(),
      'postalCode': postalCode.trim(),
      'floorNumber': floorNumber.trim(),
      'isDefault': isDefault,
      'updatedAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : DateTime.now().toIso8601String(),
    };
  }

  /// Normalized key used to detect duplicate addresses for a user.
  String get duplicateKey {
    String norm(String value) =>
        value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return [
      norm(streetAddress),
      norm(area),
      norm(city),
      norm(postalCode),
      norm(floorNumber),
    ].join('|');
  }

  String get fullAddress {
    final parts = <String>[
      streetAddress.trim(),
      if (floorNumber.trim().isNotEmpty) 'Floor ${floorNumber.trim()}',
      if (area.trim().isNotEmpty) area.trim(),
      city.trim(),
      if (postalCode.trim().isNotEmpty) postalCode.trim(),
    ].where((p) => p.isNotEmpty).toList();
    return parts.join(', ');
  }

  UserAddress copyWith({
    String? id,
    String? addressType,
    String? recipientName,
    String? phone,
    String? streetAddress,
    String? area,
    String? city,
    String? postalCode,
    String? floorNumber,
    bool? isDefault,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserAddress(
      id: id ?? this.id,
      addressType: addressType ?? this.addressType,
      recipientName: recipientName ?? this.recipientName,
      phone: phone ?? this.phone,
      streetAddress: streetAddress ?? this.streetAddress,
      area: area ?? this.area,
      city: city ?? this.city,
      postalCode: postalCode ?? this.postalCode,
      floorNumber: floorNumber ?? this.floorNumber,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
