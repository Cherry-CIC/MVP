class SellerListing {
  final String id;
  final String name;
  final List<String> imageUrls;
  final double? price;
  final String? userId;
  final String? status;
  final int? number;

  // A sale notice requires the API's explicit sold status.
  bool get isSold => status == 'sold';
  bool get isHidden => status == 'unlisted';

  bool get isKnownSold => status?.toLowerCase() == 'sold' || (number != null && number! <= 0);
  bool get canEdit => !isKnownSold && (status == 'active' || status == 'unlisted') && number != null && number! > 0;

  const SellerListing({
    required this.id,
    required this.name,
    required this.imageUrls,
    required this.price,
    this.userId,
    this.status,
    this.number,
  });

  SellerListing withVisibility({required bool hidden}) => SellerListing(
    id: id,
    name: name,
    imageUrls: imageUrls,
    price: price,
    userId: userId,
    status: hidden ? 'unlisted' : 'active',
    number: number,
  );

  static SellerListing? tryFromJson(dynamic value) {
    if (value is! Map) {
      return null;
    }

    final json = Map<String, dynamic>.from(value);
    final id = json['id'];
    if (id is! String || id.trim().isEmpty) {
      return null;
    }

    final rawName = json['name'] ?? json['title'];
    final rawImages = json['product_images'] ?? json['images'] ?? json['productImages'];

    return SellerListing(
      id: id.trim(),
      name: rawName is String ? rawName.trim() : '',
      imageUrls: rawImages is List
          ? rawImages
                .whereType<String>()
                .map((imageUrl) => imageUrl.trim())
                .where((imageUrl) => imageUrl.isNotEmpty)
                .toList(growable: false)
          : const [],
      price: _parsePrice(json['price']),
      userId: (json['userId'] ?? json['user_id']) is String ? (json['userId'] ?? json['user_id']) as String : null,
      status: json['status'] is String ? json['status'] as String : null,
      number: int.tryParse('${json['number']}'),
    );
  }

  static double? _parsePrice(dynamic value) {
    double? parsedPrice;
    if (value is num) {
      parsedPrice = value.toDouble();
    } else if (value is String) {
      parsedPrice = double.tryParse(value.trim());
    }

    if (parsedPrice == null || !parsedPrice.isFinite || parsedPrice.isNegative) {
      return null;
    }
    return parsedPrice;
  }
}
