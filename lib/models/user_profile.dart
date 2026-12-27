import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/screen_catalog.dart';

/// Persistent user profile stored at `users/{uid}` in Cloud Firestore.
class UserProfile {
  final String uid;
  final String name;
  final String email;
  final String? photoUrl;
  final String phone;
  final String city;
  final String bio;
  final String skillLevel;
  final String favoriteCategory;
  final AppRole role;

  /// Blocked accounts can sign in but cannot use the marketplace.
  final bool isBlocked;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    this.photoUrl,
    this.phone = '',
    this.city = 'Lahore',
    this.bio = 'Crochet lover',
    this.skillLevel = 'Beginner',
    this.favoriteCategory = 'Amigurumi',
    this.role = AppRole.customer,
    this.isBlocked = false,
    this.createdAt,
    this.updatedAt,
  });

  static AppRole parseRole(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'vendor':
        return AppRole.vendor;
      case 'admin':
        return AppRole.admin;
      case 'customer':
      default:
        return AppRole.customer;
    }
  }

  static String roleToString(AppRole role) {
    switch (role) {
      case AppRole.vendor:
        return 'vendor';
      case AppRole.admin:
        return 'admin';
      case AppRole.customer:
        return 'customer';
    }
  }

  static DateTime? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  factory UserProfile.fromMap(Map<String, dynamic> map, {String? uid}) {
    final resolvedUid = (map['uid'] as String?)?.trim();
    return UserProfile(
      uid: (resolvedUid != null && resolvedUid.isNotEmpty)
          ? resolvedUid
          : (uid ?? ''),
      name: (map['name'] as String?)?.trim() ?? '',
      email: (map['email'] as String?)?.trim() ?? '',
      photoUrl: (map['photoUrl'] as String?)?.trim(),
      phone: (map['phone'] as String?)?.trim() ?? '',
      city: (map['city'] as String?)?.trim().isNotEmpty == true
          ? (map['city'] as String).trim()
          : 'Lahore',
      bio: (map['bio'] as String?)?.trim().isNotEmpty == true
          ? (map['bio'] as String).trim()
          : 'Crochet lover',
      skillLevel: (map['skillLevel'] as String?)?.trim().isNotEmpty == true
          ? (map['skillLevel'] as String).trim()
          : 'Beginner',
      favoriteCategory:
          (map['favoriteCategory'] as String?)?.trim().isNotEmpty == true
              ? (map['favoriteCategory'] as String).trim()
              : 'Amigurumi',
      role: parseRole(map['role'] as String?),
      isBlocked: map['isBlocked'] == true,
      createdAt: _parseTimestamp(map['createdAt']),
      updatedAt: _parseTimestamp(map['updatedAt']),
    );
  }

  /// Map used when creating a brand-new `users/{uid}` document.
  /// Always enforces `customer` role on client creation.
  Map<String, dynamic> toCreateMap({bool useServerTimestamp = true}) {
    final ts = useServerTimestamp
        ? FieldValue.serverTimestamp()
        : DateTime.now().toIso8601String();
    return <String, dynamic>{
      'uid': uid,
      'name': name,
      'email': email,
      'photoUrl': photoUrl,
      'phone': phone,
      'city': city,
      'bio': bio,
      'skillLevel': skillLevel,
      'favoriteCategory': favoriteCategory,
      'role': roleToString(AppRole.customer),
      'createdAt': ts,
      'updatedAt': ts,
    };
  }

  /// Map used when a user edits their own profile fields.
  /// Intentionally excludes `role`, `uid`, and `createdAt`.
  Map<String, dynamic> toProfileUpdateMap({bool useServerTimestamp = true}) {
    return <String, dynamic>{
      'name': name,
      'bio': bio,
      'city': city,
      'phone': phone,
      'skillLevel': skillLevel,
      'favoriteCategory': favoriteCategory,
      if (photoUrl != null) 'photoUrl': photoUrl,
      'updatedAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : DateTime.now().toIso8601String(),
    };
  }

  UserProfile copyWith({
    String? name,
    String? email,
    String? photoUrl,
    String? phone,
    String? city,
    String? bio,
    String? skillLevel,
    String? favoriteCategory,
    AppRole? role,
    bool? isBlocked,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      uid: uid,
      name: name ?? this.name,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      phone: phone ?? this.phone,
      city: city ?? this.city,
      bio: bio ?? this.bio,
      skillLevel: skillLevel ?? this.skillLevel,
      favoriteCategory: favoriteCategory ?? this.favoriteCategory,
      role: role ?? this.role,
      isBlocked: isBlocked ?? this.isBlocked,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  String get displayNameOrEmail {
    if (name.trim().isNotEmpty) return name.trim();
    if (email.trim().isNotEmpty) return email.trim();
    return 'Crafter';
  }

  String get firstNameOrEmail {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) {
      return trimmed.split(RegExp(r'\s+')).first;
    }
    if (email.trim().isNotEmpty) return email.trim();
    return 'Crafter';
  }
}

/// Persistent vendor application / storefront record stored at `vendors/{uid}`.
class VendorApplication {
  final String uid;
  final String ownerUid;
  final String studioName;
  final String bio;
  final String location;
  final String imagePath;
  final String status; // 'Pending', 'Active', 'Suspended'
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const VendorApplication({
    required this.uid,
    required this.ownerUid,
    required this.studioName,
    required this.bio,
    required this.location,
    this.imagePath = '',
    this.status = 'Pending',
    this.createdAt,
    this.updatedAt,
  });

  bool get isPending => status == 'Pending';
  bool get isActive => status == 'Active';
  bool get isSuspended => status == 'Suspended';

  factory VendorApplication.fromMap(Map<String, dynamic> map, {String? uid}) {
    return VendorApplication(
      uid: uid ?? (map['ownerUid'] as String? ?? ''),
      ownerUid: (map['ownerUid'] as String?) ?? (uid ?? ''),
      studioName: (map['name'] as String?)?.trim() ?? '',
      bio: (map['bio'] as String?)?.trim() ?? '',
      location: (map['location'] as String?)?.trim() ?? '',
      imagePath: (map['imagePath'] as String?)?.trim() ?? '',
      status: (map['status'] as String?)?.trim().isNotEmpty == true
          ? (map['status'] as String).trim()
          : 'Pending',
      createdAt: UserProfile._parseTimestamp(map['createdAt']),
      updatedAt: UserProfile._parseTimestamp(map['updatedAt']),
    );
  }

  Map<String, dynamic> toCreateMap({bool useServerTimestamp = true}) {
    final ts = useServerTimestamp
        ? FieldValue.serverTimestamp()
        : DateTime.now().toIso8601String();
    final letter = studioName.trim().isNotEmpty
        ? studioName.trim()[0].toUpperCase()
        : 'S';
    return <String, dynamic>{
      'ownerUid': ownerUid,
      'name': studioName.trim(),
      'avatarLetter': letter,
      'bio': bio.trim(),
      'location': location.trim(),
      'status': 'Pending',
      'rating': 0,
      'totalOrders': 0,
      'reviewsCount': 0,
      'createdAt': ts,
      'updatedAt': ts,
    };
  }
}
