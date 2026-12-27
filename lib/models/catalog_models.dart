import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/local_image_gallery.dart';
import 'app_models.dart';

DateTime? _parseCatalogTimestamp(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

/// Persistent category document stored at `categories/{categoryId}`.
class CategoryItem {
  final String id;
  final String name;
  final String imagePath;
  final int order;

  const CategoryItem({
    required this.id,
    required this.name,
    this.imagePath = '',
    this.order = 0,
  });

  factory CategoryItem.fromMap(Map<String, dynamic> map, {required String id}) {
    final name = (map['name'] as String?)?.trim() ?? '';
    final storedImage = (map['imagePath'] as String?)?.trim() ?? '';
    return CategoryItem(
      id: id,
      name: name,
      imagePath: storedImage.isNotEmpty
          ? storedImage
          : LocalImageGallery.categoryImageFor(name),
      order: (map['order'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap({bool useServerTimestamp = true}) {
    final ts = useServerTimestamp
        ? FieldValue.serverTimestamp()
        : DateTime.now().toIso8601String();
    return <String, dynamic>{
      'name': name.trim(),
      'imagePath': imagePath.trim().isNotEmpty
          ? imagePath.trim()
          : LocalImageGallery.categoryImageFor(name),
      'order': order,
      'createdAt': ts,
      'updatedAt': ts,
    };
  }
}

/// Individual crochet pattern step stored at `products/{productId}/steps/{stepId}`.
class PatternStepModel {
  final String id;
  final int stepNumber;
  final String instruction;
  final String craftingTip;

  const PatternStepModel({
    this.id = '',
    required this.stepNumber,
    required this.instruction,
    this.craftingTip = '',
  });

  factory PatternStepModel.fromMap(
    Map<String, dynamic> map, {
    required String id,
  }) {
    return PatternStepModel(
      id: id,
      stepNumber: (map['stepNumber'] as num?)?.toInt() ?? 1,
      instruction: (map['instruction'] as String?)?.trim() ?? '',
      craftingTip: (map['craftingTip'] as String?)?.trim() ?? '',
    );
  }

  Map<String, dynamic> toMap({
    required int totalSteps,
    bool useServerTimestamp = true,
  }) {
    final ts = useServerTimestamp
        ? FieldValue.serverTimestamp()
        : DateTime.now().toIso8601String();
    return <String, dynamic>{
      'stepNumber': stepNumber,
      'totalSteps': totalSteps,
      'instruction': instruction.trim(),
      'craftingTip': craftingTip.trim(),
      'updatedAt': ts,
    };
  }

  PatternStep toPatternStep({required int totalSteps}) {
    return PatternStep(
      stepNumber: stepNumber,
      totalSteps: totalSteps,
      instruction: instruction,
      craftingTip: craftingTip,
    );
  }

  PatternStepModel copyWith({
    String? id,
    int? stepNumber,
    String? instruction,
    String? craftingTip,
  }) {
    return PatternStepModel(
      id: id ?? this.id,
      stepNumber: stepNumber ?? this.stepNumber,
      instruction: instruction ?? this.instruction,
      craftingTip: craftingTip ?? this.craftingTip,
    );
  }
}

/// Persistent product or digital crochet pattern stored at `products/{productId}`.
class CatalogListing {
  final String id;
  final String vendorId;
  final String maker;
  final String title;
  final int price;
  final double rating;
  final int reviewsCount;
  final String imagePath;
  final List<String> imageUrls;
  final String category;
  final String hookSize;
  final String yarnType;
  final String difficulty;
  final String makingTime;
  final String instructions;
  final bool isPattern;
  final bool isActive;

  /// Set by an admin; the vendor cannot make the listing visible again.
  final bool hiddenByAdmin;

  /// Set on every listing of a vendor while their studio is suspended.
  final bool vendorSuspended;
  final bool isFavorite;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CatalogListing({
    required this.id,
    required this.vendorId,
    required this.maker,
    required this.title,
    required this.price,
    this.rating = 5.0,
    this.reviewsCount = 0,
    required this.imagePath,
    this.imageUrls = const [],
    required this.category,
    this.hookSize = '3.5 mm',
    this.yarnType = 'Cotton DK',
    this.difficulty = 'Beginner',
    this.makingTime = '3 days',
    this.instructions = '',
    this.isPattern = false,
    this.isActive = true,
    this.hiddenByAdmin = false,
    this.vendorSuspended = false,
    this.isFavorite = false,
    this.createdAt,
    this.updatedAt,
  });

  /// Whether customers can see and buy this listing.
  bool get isVisible => isActive && !hiddenByAdmin && !vendorSuspended;

  factory CatalogListing.fromMap(
    Map<String, dynamic> map, {
    required String id,
  }) {
    final rawUrls = (map['imageUrls'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    final primaryImage = (map['imagePath'] as String?)?.trim() ?? '';
    final resolvedPrimary = primaryImage.isNotEmpty
        ? primaryImage
        : (rawUrls.isNotEmpty ? rawUrls.first : '');
    final resolvedUrls = rawUrls.isNotEmpty
        ? rawUrls
        : (resolvedPrimary.isNotEmpty ? [resolvedPrimary] : const <String>[]);

    return CatalogListing(
      id: id,
      vendorId: (map['vendorId'] as String?)?.trim() ?? '',
      maker: (map['maker'] as String?)?.trim() ?? 'Loop & Lace Studio',
      title: (map['title'] as String?)?.trim() ?? '',
      price: (map['price'] as num?)?.toInt() ?? 0,
      rating: (map['rating'] as num?)?.toDouble() ?? 5.0,
      reviewsCount: (map['reviewsCount'] as num?)?.toInt() ?? 0,
      imagePath: resolvedPrimary,
      imageUrls: resolvedUrls,
      category: (map['category'] as String?)?.trim() ?? 'Amigurumi',
      hookSize: (map['hookSize'] as String?)?.trim().isNotEmpty == true
          ? (map['hookSize'] as String).trim()
          : '3.5 mm',
      yarnType: (map['yarnType'] as String?)?.trim().isNotEmpty == true
          ? (map['yarnType'] as String).trim()
          : 'Cotton DK',
      difficulty: (map['difficulty'] as String?)?.trim().isNotEmpty == true
          ? (map['difficulty'] as String).trim()
          : 'Beginner',
      makingTime: (map['makingTime'] as String?)?.trim().isNotEmpty == true
          ? (map['makingTime'] as String).trim()
          : '3 days',
      instructions: (map['instructions'] as String?)?.trim() ?? '',
      isPattern: map['isPattern'] == true,
      isActive: map['isActive'] != false,
      hiddenByAdmin: map['hiddenByAdmin'] == true,
      vendorSuspended: map['vendorSuspended'] == true,
      isFavorite: map['isFavorite'] == true,
      createdAt: _parseCatalogTimestamp(map['createdAt']),
      updatedAt: _parseCatalogTimestamp(map['updatedAt']),
    );
  }

  Map<String, dynamic> toCreateMap({
    bool useServerTimestamp = true,
    bool isSeed = false,
  }) {
    final ts = useServerTimestamp
        ? FieldValue.serverTimestamp()
        : DateTime.now().toIso8601String();
    final urls = imageUrls.isNotEmpty
        ? imageUrls
        : (imagePath.isNotEmpty ? [imagePath] : const <String>[]);
    return <String, dynamic>{
      'vendorId': vendorId,
      'maker': maker.trim(),
      'title': title.trim(),
      'price': price,
      'rating': rating,
      'reviewsCount': reviewsCount,
      'imagePath': urls.isNotEmpty ? urls.first : imagePath,
      'imageUrls': urls,
      'category': category.trim(),
      'hookSize': hookSize.trim(),
      'yarnType': yarnType.trim(),
      'difficulty': difficulty.trim(),
      'makingTime': makingTime.trim(),
      'instructions': instructions.trim(),
      'isPattern': isPattern,
      'isActive': isActive,
      'isFavorite': isFavorite,
      if (isSeed) 'isSeed': true,
      'createdAt': ts,
      'updatedAt': ts,
    };
  }

  Map<String, dynamic> toUpdateMap({bool useServerTimestamp = true}) {
    final urls = imageUrls.isNotEmpty
        ? imageUrls
        : (imagePath.isNotEmpty ? [imagePath] : const <String>[]);
    return <String, dynamic>{
      'maker': maker.trim(),
      'title': title.trim(),
      'price': price,
      'imagePath': urls.isNotEmpty ? urls.first : imagePath,
      'imageUrls': urls,
      'category': category.trim(),
      'hookSize': hookSize.trim(),
      'yarnType': yarnType.trim(),
      'difficulty': difficulty.trim(),
      'makingTime': makingTime.trim(),
      'instructions': instructions.trim(),
      'isPattern': isPattern,
      'isActive': isActive,
      'updatedAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : DateTime.now().toIso8601String(),
    };
  }

  ProductItem toProductItem() {
    return ProductItem(
      id: id,
      vendorId: vendorId,
      title: title,
      maker: maker,
      price: price,
      rating: (rating * 10).round() / 10,
      reviewsCount: reviewsCount,
      imagePath: imagePath,
      category: category,
      hookSize: hookSize,
      yarnType: yarnType,
      difficulty: difficulty,
      isPattern: isPattern,
      isFavorite: isFavorite,
    );
  }

  CatalogListing copyWith({
    String? id,
    String? vendorId,
    String? maker,
    String? title,
    int? price,
    double? rating,
    int? reviewsCount,
    String? imagePath,
    List<String>? imageUrls,
    String? category,
    String? hookSize,
    String? yarnType,
    String? difficulty,
    String? makingTime,
    String? instructions,
    bool? isPattern,
    bool? isActive,
    bool? hiddenByAdmin,
    bool? vendorSuspended,
    bool? isFavorite,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return CatalogListing(
      id: id ?? this.id,
      vendorId: vendorId ?? this.vendorId,
      maker: maker ?? this.maker,
      title: title ?? this.title,
      price: price ?? this.price,
      rating: rating ?? this.rating,
      reviewsCount: reviewsCount ?? this.reviewsCount,
      imagePath: imagePath ?? this.imagePath,
      imageUrls: imageUrls ?? this.imageUrls,
      category: category ?? this.category,
      hookSize: hookSize ?? this.hookSize,
      yarnType: yarnType ?? this.yarnType,
      difficulty: difficulty ?? this.difficulty,
      makingTime: makingTime ?? this.makingTime,
      instructions: instructions ?? this.instructions,
      isPattern: isPattern ?? this.isPattern,
      isActive: isActive ?? this.isActive,
      hiddenByAdmin: hiddenByAdmin ?? this.hiddenByAdmin,
      vendorSuspended: vendorSuspended ?? this.vendorSuspended,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
