import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_models.dart';

DateTime? parseMarketplaceTimestamp(dynamic value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  return null;
}

String formatMarketplaceDate(DateTime? dt) {
  if (dt == null) return 'Just now';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
}

String formatRelativeTime(DateTime? dt) {
  if (dt == null) return 'Just now';
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hr ago';
  if (diff.inDays == 1) return 'Yesterday';
  if (diff.inDays < 7) return '${diff.inDays} days ago';
  return formatMarketplaceDate(dt);
}

/// Persistent cart line item stored at `users/{uid}/cart/{cartItemId}`.
class CartEntry {
  final String id;
  final String productId;
  final String vendorId;
  final String title;
  final String maker;
  final int price;
  final String imagePath;
  final String category;
  final bool isPattern;
  final String selectedColor;
  final int quantity;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CartEntry({
    required this.id,
    required this.productId,
    this.vendorId = '',
    required this.title,
    required this.maker,
    required this.price,
    required this.imagePath,
    required this.category,
    this.isPattern = false,
    this.selectedColor = 'Blush Pink',
    this.quantity = 1,
    this.createdAt,
    this.updatedAt,
  });

  int get totalPrice => price * quantity;

  static String buildCartId(String productId, String color) {
    final colorSlug = color
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return '${productId}_${colorSlug.isEmpty ? 'default' : colorSlug}';
  }

  factory CartEntry.fromMap(Map<String, dynamic> map, {required String id}) {
    return CartEntry(
      id: id,
      productId: (map['productId'] as String?)?.trim() ?? id,
      vendorId: (map['vendorId'] as String?)?.trim() ?? '',
      title: (map['title'] as String?)?.trim() ?? '',
      maker: (map['maker'] as String?)?.trim() ?? 'Loop & Lace Studio',
      price: (map['price'] as num?)?.toInt() ?? 0,
      imagePath: (map['imagePath'] as String?)?.trim() ?? '',
      category: (map['category'] as String?)?.trim() ?? 'Amigurumi',
      isPattern: map['isPattern'] == true,
      selectedColor: (map['selectedColor'] as String?)?.trim().isNotEmpty == true
          ? (map['selectedColor'] as String).trim()
          : 'Blush Pink',
      quantity: ((map['quantity'] as num?)?.toInt() ?? 1).clamp(1, 99),
      createdAt: parseMarketplaceTimestamp(map['createdAt']),
      updatedAt: parseMarketplaceTimestamp(map['updatedAt']),
    );
  }

  Map<String, dynamic> toCreateMap({bool useServerTimestamp = true}) {
    final ts = useServerTimestamp
        ? FieldValue.serverTimestamp()
        : DateTime.now().toIso8601String();
    return <String, dynamic>{
      'productId': productId,
      'vendorId': vendorId,
      'title': title,
      'maker': maker,
      'price': price,
      'imagePath': imagePath,
      'category': category,
      'isPattern': isPattern,
      'selectedColor': selectedColor,
      'quantity': quantity,
      'createdAt': ts,
      'updatedAt': ts,
    };
  }

  CartItem toCartItem() {
    return CartItem(
      product: ProductItem(
        id: productId,
        vendorId: vendorId,
        title: title,
        maker: maker,
        price: price,
        rating: 5.0,
        reviewsCount: 0,
        imagePath: imagePath,
        category: category,
        isPattern: isPattern,
      ),
      quantity: quantity,
      selectedColor: selectedColor,
    );
  }
}

/// Line item snapshot stored inside an `orders/{orderId}` document.
class OrderLineItem {
  final String productId;
  final String vendorId;
  final String title;
  final String maker;
  final int price;
  final int quantity;
  final String selectedColor;
  final String imagePath;
  final bool isPattern;

  const OrderLineItem({
    required this.productId,
    required this.vendorId,
    required this.title,
    required this.maker,
    required this.price,
    required this.quantity,
    required this.selectedColor,
    required this.imagePath,
    this.isPattern = false,
  });

  int get lineTotal => price * quantity;

  factory OrderLineItem.fromMap(Map<String, dynamic> map) {
    return OrderLineItem(
      productId: (map['productId'] as String?)?.trim() ?? '',
      vendorId: (map['vendorId'] as String?)?.trim() ?? '',
      title: (map['title'] as String?)?.trim() ?? '',
      maker: (map['maker'] as String?)?.trim() ?? 'Loop & Lace Studio',
      price: (map['price'] as num?)?.toInt() ?? 0,
      quantity: (map['quantity'] as num?)?.toInt() ?? 1,
      selectedColor: (map['selectedColor'] as String?)?.trim() ?? 'Blush Pink',
      imagePath: (map['imagePath'] as String?)?.trim() ?? '',
      isPattern: map['isPattern'] == true,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'productId': productId,
      'vendorId': vendorId,
      'title': title,
      'maker': maker,
      'price': price,
      'quantity': quantity,
      'selectedColor': selectedColor,
      'imagePath': imagePath,
      'isPattern': isPattern,
    };
  }
}

/// Persistent order stored in `orders/{orderId}`.
class OrderRecord {
  final String id;
  final String orderNumber;
  final String customerId;
  final String customerName;
  final String customerEmail;
  final String customerPhone;
  final String recipientName;
  final String deliveryAddressText;
  final String city;
  final List<OrderLineItem> items;
  final List<String> vendorIds;
  final List<String> makerNames;
  final String primaryMaker;
  final String primaryImage;
  final int subtotal;
  final int deliveryFee;
  final int discount;
  final int totalAmount;
  final String promoCode;
  final String shippingSpeed;
  final String paymentMethod;
  final String makerNote;
  final String trackingNumber;
  final OrderStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const OrderRecord({
    required this.id,
    required this.orderNumber,
    required this.customerId,
    required this.customerName,
    this.customerEmail = '',
    this.customerPhone = '',
    required this.recipientName,
    required this.deliveryAddressText,
    required this.city,
    required this.items,
    required this.vendorIds,
    this.makerNames = const [],
    required this.primaryMaker,
    required this.primaryImage,
    required this.subtotal,
    required this.deliveryFee,
    this.discount = 0,
    required this.totalAmount,
    this.promoCode = '',
    this.shippingSpeed = 'Standard Courier Delivery',
    this.paymentMethod = 'Cash on Delivery',
    this.makerNote = '',
    this.trackingNumber = '',
    this.status = OrderStatus.pending,
    this.createdAt,
    this.updatedAt,
  });

  static OrderStatus parseStatus(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'making':
        return OrderStatus.making;
      case 'shipped':
        return OrderStatus.shipped;
      case 'delivered':
        return OrderStatus.delivered;
      case 'cancelled':
        return OrderStatus.cancelled;
      case 'pending':
      default:
        return OrderStatus.pending;
    }
  }

  static String statusToString(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'pending';
      case OrderStatus.making:
        return 'making';
      case OrderStatus.shipped:
        return 'shipped';
      case OrderStatus.delivered:
        return 'delivered';
      case OrderStatus.cancelled:
        return 'cancelled';
    }
  }

  String get statusLabel {
    switch (status) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.making:
        return 'Making';
      case OrderStatus.shipped:
        return 'Shipped';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  String get primaryVendorId => vendorIds.isNotEmpty ? vendorIds.first : '';

  /// Price of the items [vendorId] sells in this order, without delivery.
  /// Demo orders carry the vendor id 'seed'; those count as a whole.
  int totalForVendor(String vendorId, String studioName) {
    final studio = studioName.trim().toLowerCase();
    final own = items.where(
      (i) =>
          i.vendorId == vendorId ||
          (studio.isNotEmpty && i.maker.trim().toLowerCase() == studio),
    );
    if (own.isEmpty) return subtotal;
    return own.fold(0, (total, i) => total + i.lineTotal);
  }

  int get totalItemCount => items.fold(0, (total, i) => total + i.quantity);

  String get dateText {
    final formatted = formatMarketplaceDate(createdAt);
    final count = totalItemCount;
    return '$formatted • $count ${count == 1 ? 'item' : 'items'}';
  }

  factory OrderRecord.fromMap(Map<String, dynamic> map, {required String id}) {
    final rawItems = (map['items'] as List<dynamic>?)
            ?.whereType<Map>()
            .map((e) => OrderLineItem.fromMap(Map<String, dynamic>.from(e)))
            .toList() ??
        const <OrderLineItem>[];

    final rawVendors = (map['vendorIds'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];

    final rawMakers = (map['makerNames'] as List<dynamic>?)
            ?.map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];

    return OrderRecord(
      id: id,
      orderNumber: (map['orderNumber'] as String?)?.trim().isNotEmpty == true
          ? (map['orderNumber'] as String).trim()
          : '#${id.substring(0, id.length >= 6 ? 6 : id.length).toUpperCase()}',
      customerId: (map['customerId'] as String?)?.trim() ?? '',
      customerName: (map['customerName'] as String?)?.trim() ?? 'Crafter',
      customerEmail: (map['customerEmail'] as String?)?.trim() ?? '',
      customerPhone: (map['customerPhone'] as String?)?.trim() ?? '',
      recipientName: (map['recipientName'] as String?)?.trim() ??
          (map['customerName'] as String?)?.trim() ??
          'Crafter',
      deliveryAddressText:
          (map['deliveryAddressText'] as String?)?.trim() ?? '',
      city: (map['city'] as String?)?.trim() ?? 'Lahore',
      items: rawItems,
      vendorIds: rawVendors,
      makerNames: rawMakers,
      primaryMaker: (map['primaryMaker'] as String?)?.trim() ??
          (rawItems.isNotEmpty ? rawItems.first.maker : 'Loop & Lace Studio'),
      primaryImage: (map['primaryImage'] as String?)?.trim() ??
          (rawItems.isNotEmpty ? rawItems.first.imagePath : ''),
      subtotal: (map['subtotal'] as num?)?.toInt() ?? 0,
      deliveryFee: (map['deliveryFee'] as num?)?.toInt() ?? 0,
      discount: (map['discount'] as num?)?.toInt() ?? 0,
      totalAmount: (map['totalAmount'] as num?)?.toInt() ?? 0,
      promoCode: (map['promoCode'] as String?)?.trim() ?? '',
      shippingSpeed: (map['shippingSpeed'] as String?)?.trim() ??
          'Standard Courier Delivery',
      paymentMethod:
          (map['paymentMethod'] as String?)?.trim() ?? 'Cash on Delivery',
      makerNote: (map['makerNote'] as String?)?.trim() ?? '',
      trackingNumber: (map['trackingNumber'] as String?)?.trim() ?? '',
      status: parseStatus(map['status'] as String?),
      createdAt: parseMarketplaceTimestamp(map['createdAt']),
      updatedAt: parseMarketplaceTimestamp(map['updatedAt']),
    );
  }

  Map<String, dynamic> toCreateMap({bool useServerTimestamp = true}) {
    final ts = useServerTimestamp
        ? FieldValue.serverTimestamp()
        : DateTime.now().toIso8601String();
    return <String, dynamic>{
      'orderNumber': orderNumber,
      'customerId': customerId,
      'customerName': customerName,
      'customerEmail': customerEmail,
      'customerPhone': customerPhone,
      'recipientName': recipientName,
      'deliveryAddressText': deliveryAddressText,
      'city': city,
      'items': items.map((i) => i.toMap()).toList(),
      'vendorIds': vendorIds,
      'makerNames': makerNames,
      'primaryMaker': primaryMaker,
      'primaryImage': primaryImage,
      'subtotal': subtotal,
      'deliveryFee': deliveryFee,
      'discount': discount,
      'totalAmount': totalAmount,
      'promoCode': promoCode,
      'shippingSpeed': shippingSpeed,
      'paymentMethod': paymentMethod,
      'makerNote': makerNote,
      'trackingNumber': trackingNumber,
      'status': 'pending',
      'createdAt': ts,
      'updatedAt': ts,
    };
  }

  OrderItem toOrderItem() {
    return OrderItem(
      orderId: orderNumber,
      dateText: dateText,
      itemNames: items.map((i) => i.title).toList(),
      primaryImage: primaryImage,
      totalAmount: totalAmount,
      status: status,
      buyerName: recipientName,
      city: city,
    );
  }
}

/// Persistent custom crochet order request in `custom_requests/{requestId}`.
class CustomOrderRecord {
  final String id;
  final String customerId;
  final String customerName;
  final String vendorId;
  final String makerName;
  final String title;
  final String description;
  final String category;
  final String colorHex;
  final String colorName;
  final String size;
  final String estimatedBudget;
  final String requestedDeadline;
  final String referenceImagePath;
  final int? quotedPrice;
  final CustomRequestStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const CustomOrderRecord({
    required this.id,
    required this.customerId,
    required this.customerName,
    this.vendorId = '',
    this.makerName = 'Any Available Maker',
    required this.title,
    required this.description,
    required this.category,
    this.colorHex = '0xFFD4798D',
    this.colorName = 'Blush Pink',
    this.size = 'M',
    required this.estimatedBudget,
    required this.requestedDeadline,
    this.referenceImagePath = '',
    this.quotedPrice,
    this.status = CustomRequestStatus.reviewing,
    this.createdAt,
    this.updatedAt,
  });

  static CustomRequestStatus parseStatus(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'quotesent':
      case 'quote_sent':
        return CustomRequestStatus.quoteSent;
      case 'inprogress':
      case 'in_progress':
        return CustomRequestStatus.inProgress;
      case 'completed':
        return CustomRequestStatus.completed;
      case 'declined':
        return CustomRequestStatus.declined;
      case 'reviewing':
      default:
        return CustomRequestStatus.reviewing;
    }
  }

  static String statusToString(CustomRequestStatus status) {
    switch (status) {
      case CustomRequestStatus.reviewing:
        return 'reviewing';
      case CustomRequestStatus.quoteSent:
        return 'quoteSent';
      case CustomRequestStatus.inProgress:
        return 'inProgress';
      case CustomRequestStatus.completed:
        return 'completed';
      case CustomRequestStatus.declined:
        return 'declined';
    }
  }

  String get statusLabel {
    switch (status) {
      case CustomRequestStatus.reviewing:
        return 'Reviewing';
      case CustomRequestStatus.quoteSent:
        return 'Quote Ready';
      case CustomRequestStatus.inProgress:
        return 'In Making';
      case CustomRequestStatus.completed:
        return 'Completed';
      case CustomRequestStatus.declined:
        return 'Declined';
    }
  }

  factory CustomOrderRecord.fromMap(
    Map<String, dynamic> map, {
    required String id,
  }) {
    return CustomOrderRecord(
      id: id,
      customerId: (map['customerId'] as String?)?.trim() ?? '',
      customerName: (map['customerName'] as String?)?.trim() ?? 'Crafter',
      vendorId: (map['vendorId'] as String?)?.trim() ?? '',
      makerName: (map['makerName'] as String?)?.trim().isNotEmpty == true
          ? (map['makerName'] as String).trim()
          : 'Any Available Maker',
      title: (map['title'] as String?)?.trim() ?? 'Custom Crochet Piece',
      description: (map['description'] as String?)?.trim() ?? '',
      category: (map['category'] as String?)?.trim() ?? 'Amigurumi',
      colorHex: (map['colorHex'] as String?)?.trim() ?? '0xFFD4798D',
      colorName: (map['colorName'] as String?)?.trim() ?? 'Blush Pink',
      size: (map['size'] as String?)?.trim() ?? 'M',
      estimatedBudget: (map['estimatedBudget'] as String?)?.trim() ?? '',
      requestedDeadline: (map['requestedDeadline'] as String?)?.trim() ?? '',
      referenceImagePath:
          (map['referenceImagePath'] as String?)?.trim() ?? '',
      quotedPrice: (map['quotedPrice'] as num?)?.toInt(),
      status: parseStatus(map['status'] as String?),
      createdAt: parseMarketplaceTimestamp(map['createdAt']),
      updatedAt: parseMarketplaceTimestamp(map['updatedAt']),
    );
  }

  Map<String, dynamic> toCreateMap({bool useServerTimestamp = true}) {
    final ts = useServerTimestamp
        ? FieldValue.serverTimestamp()
        : DateTime.now().toIso8601String();
    return <String, dynamic>{
      'customerId': customerId,
      'customerName': customerName,
      'vendorId': vendorId,
      'makerName': makerName,
      'title': title,
      'description': description,
      'category': category,
      'colorHex': colorHex,
      'colorName': colorName,
      'size': size,
      'estimatedBudget': estimatedBudget,
      'requestedDeadline': requestedDeadline,
      'referenceImagePath': referenceImagePath,
      'quotedPrice': quotedPrice,
      'status': 'reviewing',
      'createdAt': ts,
      'updatedAt': ts,
    };
  }
}

/// Persistent review stored in `reviews/{reviewId}`.
class ProductReview {
  final String id;
  final String productId;
  final String productTitle;
  final String vendorId;
  final String makerName;
  final String customerId;
  final String userName;
  final double rating;
  final String comment;
  final List<String> tags;
  final String referenceImagePath;
  final bool isPublic;
  final DateTime? createdAt;

  const ProductReview({
    required this.id,
    this.productId = '',
    required this.productTitle,
    this.vendorId = '',
    required this.makerName,
    required this.customerId,
    required this.userName,
    required this.rating,
    required this.comment,
    this.tags = const [],
    this.referenceImagePath = '',
    this.isPublic = true,
    this.createdAt,
  });

  String get dateText => formatRelativeTime(createdAt);

  factory ProductReview.fromMap(
    Map<String, dynamic> map, {
    required String id,
  }) {
    return ProductReview(
      id: id,
      productId: (map['productId'] as String?)?.trim() ?? '',
      productTitle: (map['productTitle'] as String?)?.trim() ?? '',
      vendorId: (map['vendorId'] as String?)?.trim() ?? '',
      makerName: (map['makerName'] as String?)?.trim() ?? '',
      customerId: (map['customerId'] as String?)?.trim() ?? '',
      userName: (map['userName'] as String?)?.trim() ?? 'Anonymous Buyer',
      rating: (map['rating'] as num?)?.toDouble() ?? 5.0,
      comment: (map['comment'] as String?)?.trim() ?? '',
      tags: (map['tags'] as List<dynamic>?)
              ?.map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList() ??
          const <String>[],
      referenceImagePath:
          (map['referenceImagePath'] as String?)?.trim() ?? '',
      isPublic: map['isPublic'] != false,
      createdAt: parseMarketplaceTimestamp(map['createdAt']),
    );
  }

  Map<String, dynamic> toCreateMap({bool useServerTimestamp = true}) {
    final ts = useServerTimestamp
        ? FieldValue.serverTimestamp()
        : DateTime.now().toIso8601String();
    return <String, dynamic>{
      'productId': productId,
      'productTitle': productTitle,
      'vendorId': vendorId,
      'makerName': makerName,
      'customerId': customerId,
      'userName': isPublic ? userName : 'Anonymous Buyer',
      'rating': rating,
      'comment': comment,
      'tags': tags,
      'referenceImagePath': referenceImagePath,
      'isPublic': isPublic,
      'createdAt': ts,
    };
  }
}

/// Persistent notification stored in `users/{uid}/notifications/{notifId}`.
class AppNotificationRecord {
  final String id;
  final String title;
  final String subtitle;
  final String type; // 'order', 'promo', 'custom', 'vendor'
  final bool isRead;
  final DateTime? createdAt;

  const AppNotificationRecord({
    required this.id,
    required this.title,
    required this.subtitle,
    this.type = 'order',
    this.isRead = false,
    this.createdAt,
  });

  String get timeAgo => formatRelativeTime(createdAt);

  factory AppNotificationRecord.fromMap(
    Map<String, dynamic> map, {
    required String id,
  }) {
    return AppNotificationRecord(
      id: id,
      title: (map['title'] as String?)?.trim() ?? '',
      subtitle: (map['subtitle'] as String?)?.trim() ?? '',
      type: (map['type'] as String?)?.trim() ?? 'order',
      isRead: map['isRead'] == true,
      createdAt: parseMarketplaceTimestamp(map['createdAt']),
    );
  }

  Map<String, dynamic> toCreateMap({bool useServerTimestamp = true}) {
    final ts = useServerTimestamp
        ? FieldValue.serverTimestamp()
        : DateTime.now().toIso8601String();
    return <String, dynamic>{
      'title': title,
      'subtitle': subtitle,
      'type': type,
      'isRead': isRead,
      'createdAt': ts,
    };
  }
}

/// Customer message stored at `support_tickets/{ticketId}`.
class SupportTicket {
  final String id;
  final String uid;
  final String email;
  final String message;
  final String status; // 'open' or 'resolved'
  final String adminReply;
  final DateTime? createdAt;

  const SupportTicket({
    required this.id,
    required this.uid,
    required this.email,
    required this.message,
    this.status = 'open',
    this.adminReply = '',
    this.createdAt,
  });

  bool get isOpen => status != 'resolved';
  String get timeAgo => formatRelativeTime(createdAt);

  factory SupportTicket.fromMap(
    Map<String, dynamic> map, {
    required String id,
  }) {
    return SupportTicket(
      id: id,
      uid: (map['uid'] as String?)?.trim() ?? '',
      email: (map['email'] as String?)?.trim() ?? '',
      message: (map['message'] as String?)?.trim() ?? '',
      status: (map['status'] as String?)?.trim() ?? 'open',
      adminReply: (map['adminReply'] as String?)?.trim() ?? '',
      createdAt: parseMarketplaceTimestamp(map['createdAt']),
    );
  }
}
