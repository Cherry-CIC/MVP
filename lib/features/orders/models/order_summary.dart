import 'package:flutter/foundation.dart' show TargetPlatform;

class OrderSummary {
  static const String fallbackCurrency = 'GBP';
  static const String fallbackProductName = 'Item unavailable';

  final String id;
  final String productId;
  final String productName;
  final String imageUrl;
  final String size;
  final String charityId;
  final String charityLogoUrl;
  final int? itemPriceMinor;
  final int? totalAmountMinor;
  final String currency;
  final String deliveryState;
  final String deliveryLabel;
  final DateTime? deliveredAt;
  final String pickupStatus;
  final DateTime? collectionDeadline;
  final DateTime? collectedAt;
  final String collectionLocationQuery;
  final String condition;
  final String paymentState;
  final String trackingNumber;
  final String trackingUrl;
  final String carrier;
  final String deliveryAddressSummary;
  final DateTime? createdAt;
  final String shipmentStatus;
  final bool shippingLabelAvailable;
  final String recipientName;

  // A locker arrival can have an earlier delivery timestamp on older orders.
  DateTime? get confirmationDeadline => (collectedAt ?? deliveredAt)?.add(const Duration(hours: 48));

  bool get hasCollectionLocation => collectionMapFallbackUri != null;

  /// Builds a platform-native map URI so the OS opens the buyer's preferred
  /// map application (Android `geo:` intent chooser/default app; Apple Maps or
  /// the iOS 18.4+ Default Navigation App on iOS/macOS), falling back to web.
  Uri? preferredCollectionMapUri(TargetPlatform platform) {
    final fallback = collectionMapFallbackUri;
    if (fallback == null) return null;

    switch (platform) {
      case TargetPlatform.android:
        return Uri(
          scheme: 'geo',
          path: '0,0',
          queryParameters: {'q': collectionLocationQuery},
        );
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return Uri.https('maps.apple.com', '/', {'q': collectionLocationQuery});
      default:
        return fallback;
    }
  }

  Uri? get collectionMapFallbackUri {
    if (collectionLocationQuery.isEmpty) return null;
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': collectionLocationQuery,
    });
    return uri.toString().length <= 2048 ? uri : null;
  }

  Uri? get trackingUri => _trackingUri(trackingUrl);

  bool get canShowCollectionReminder {
    final state = deliveryState.trim().toLowerCase();
    final pickup = pickupStatus.trim().toLowerCase();
    final isTerminal = state == 'confirmed' ||
        state == 'disputed' ||
        state == 'cancelled' ||
        state == 'failed' ||
        state == 'delivered' ||
        state == 'awaiting_confirmation';
    if (isTerminal) return false;
    return (state == 'awaiting_collection' || pickup == 'awaiting_collection') &&
        collectedAt == null &&
        (pickup.isEmpty || pickup == 'awaiting_collection') &&
        collectionDeadline != null;
  }

  bool canShowDeliveryReminder(DateTime now) =>
      deliveryState == 'awaiting_confirmation' &&
      pickupStatus != 'awaiting_collection' &&
      confirmationDeadline?.isAfter(now) == true;

  bool canShowAnyReminder(DateTime now) => canShowCollectionReminder || canShowDeliveryReminder(now);

  DateTime? get reminderDeadline => canShowCollectionReminder ? collectionDeadline : confirmationDeadline;

  const OrderSummary({
    required this.id,
    required this.productId,
    required this.productName,
    required this.imageUrl,
    required this.size,
    this.charityId = '',
    required this.charityLogoUrl,
    required this.itemPriceMinor,
    required this.totalAmountMinor,
    required this.currency,
    required this.deliveryState,
    required this.deliveryLabel,
    this.deliveredAt,
    this.pickupStatus = '',
    this.collectionDeadline,
    this.collectedAt,
    this.collectionLocationQuery = '',
    this.condition = '',
    this.paymentState = '',
    this.trackingNumber = '',
    this.trackingUrl = '',
    this.carrier = '',
    this.deliveryAddressSummary = '',
    this.createdAt,
    this.shipmentStatus = '',
    this.shippingLabelAvailable = false,
    this.recipientName = '',
  });

  static OrderSummary? tryFromOrderJson(dynamic value) {
    if (value is! Map) {
      return null;
    }

    final json = Map<String, dynamic>.from(value);
    final id = _readRequiredString(json['id']);
    if (id == null) {
      return null;
    }

    final productId = _readString(json['productId']);
    final productName = _readString(json['productName']);
    final imageUrl = _readString(json['imageUrl']);
    final shipment = json['shipment'] is Map ? Map<String, dynamic>.from(json['shipment'] as Map) : null;
    final shipping = json['shipping'] is Map ? Map<String, dynamic>.from(json['shipping'] as Map) : null;
    final deliveredAt = DateTime.tryParse(_readString(shipment?['deliveredAt']));
    final collectedAt = _readInstant(shipment?['collectedAt']) ?? _readInstant(json['collectedAt']);
    final collectionDeadline =
        _readInstant(shipment?['collectionDeadlineAt']) ??
        _readInstant(json['collectionDeadlineAt']) ??
        _readInstant(json['collectionDeadline']);
    final pickupStatus = _readFirstString([shipment?['pickupStatus'], json['pickupStatus']]);
    final pickupPoint = shipment?['pickupPoint'] ?? json['pickupPoint'] ?? json['collectionPoint'];

    return OrderSummary(
      id: id,
      productId: productId,
      productName: productName.isEmpty ? fallbackProductName : productName,
      imageUrl: imageUrl,
      size: '',
      charityId: _readString(json['charityId']),
      charityLogoUrl: '',
      itemPriceMinor: _readNonNegativeInteger(json['productAmount']),
      totalAmountMinor: _readNonNegativeInteger(json['totalAmount']),
      currency: normaliseCurrency(json['currency']),
      deliveryState: _readFirstString([
        json['deliveryState'],
        json['status'],
      ]),
      deliveryLabel: _readString(json['deliveryLabel']),
      deliveredAt: deliveredAt,
      pickupStatus: pickupStatus,
      collectionDeadline: collectionDeadline,
      collectedAt: collectedAt,
      collectionLocationQuery: _locationQuery(pickupPoint),
      paymentState: _readString(json['paymentState']),
      trackingNumber: _readFirstString([json['trackingNumber'], shipment?['trackingNumber']]),
      trackingUrl: _readFirstString([json['trackingUrl'], shipment?['trackingUrl']]),
      carrier: _readFirstString([json['carrier'], shipment?['carrier']]),
      deliveryAddressSummary: _readString(json['deliveryAddressSummary']),
      createdAt: DateTime.tryParse(_readString(json['createdAt'])),
      shipmentStatus: _readString(shipment?['status']),
      shippingLabelAvailable: json['shippingLabelAvailable'] == true || shipment?['shippingLabelAvailable'] == true,
      recipientName: _readString(shipping?['name']),
    );
  }

  static String normaliseCurrency(dynamic value) {
    final currency = _readString(value).toUpperCase();
    return RegExp(r'^[A-Z]{3}$').hasMatch(currency) ? currency : fallbackCurrency;
  }

  OrderSummary copyWith({
    String? productName,
    String? imageUrl,
    String? size,
    String? charityId,
    String? charityLogoUrl,
    String? condition,
    String? deliveryState,
    String? deliveryLabel,
    String? pickupStatus,
    DateTime? collectionDeadline,
    DateTime? collectedAt,
    String? collectionLocationQuery,
    String? paymentState,
    String? trackingNumber,
    String? trackingUrl,
    String? carrier,
    String? deliveryAddressSummary,
    DateTime? createdAt,
    String? shipmentStatus,
    bool? shippingLabelAvailable,
    String? recipientName,
  }) {
    return OrderSummary(
      id: id,
      productId: productId,
      productName: productName ?? this.productName,
      imageUrl: imageUrl ?? this.imageUrl,
      size: size ?? this.size,
      charityId: charityId ?? this.charityId,
      charityLogoUrl: charityLogoUrl ?? this.charityLogoUrl,
      itemPriceMinor: itemPriceMinor,
      totalAmountMinor: totalAmountMinor,
      currency: currency,
      deliveredAt: deliveredAt,
      pickupStatus: pickupStatus ?? this.pickupStatus,
      collectionDeadline: collectionDeadline ?? this.collectionDeadline,
      collectedAt: collectedAt ?? this.collectedAt,
      collectionLocationQuery: collectionLocationQuery ?? this.collectionLocationQuery,
      condition: condition ?? this.condition,
      paymentState: paymentState ?? this.paymentState,
      trackingNumber: trackingNumber ?? this.trackingNumber,
      trackingUrl: trackingUrl ?? this.trackingUrl,
      carrier: carrier ?? this.carrier,
      deliveryAddressSummary: deliveryAddressSummary ?? this.deliveryAddressSummary,
      createdAt: createdAt ?? this.createdAt,
      shipmentStatus: shipmentStatus ?? this.shipmentStatus,
      shippingLabelAvailable: shippingLabelAvailable ?? this.shippingLabelAvailable,
      recipientName: recipientName ?? this.recipientName,
      deliveryState: deliveryState ?? this.deliveryState,
      deliveryLabel: deliveryLabel ?? this.deliveryLabel,
    );
  }

  // API instants must carry a timezone; never interpret an ambiguous local date.
  static DateTime? _readInstant(dynamic value) {
    final text = _readString(value);
    if (!RegExp(r'(Z|[+-]\d{2}:\d{2})$', caseSensitive: false).hasMatch(text)) return null;
    return DateTime.tryParse(text)?.toUtc();
  }

  static Uri? _trackingUri(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty && uri.userInfo.isEmpty ? uri : null;
  }

  // Only build directions from the locker/pickup point — never the buyer's home shipping address.
  static String _locationQuery(dynamic value) {
    if (value is! Map) return '';
    final address = _readString(value['addressLine1']);
    final postcode = _readString(value['postalCode']);
    final country = _readString(value['country']);
    if (address.isEmpty || postcode.isEmpty || country.isEmpty) return '';
    return [
      _readString(value['name']),
      address,
      _readString(value['city']),
      postcode,
      country,
    ].where((part) => part.isNotEmpty).join(', ');
  }

  static String? _readRequiredString(dynamic value) {
    final string = _readString(value);
    return string.isEmpty ? null : string;
  }

  static String _readFirstString(Iterable<dynamic> values) {
    for (final value in values) {
      final string = _readString(value);
      if (string.isNotEmpty) {
        return string;
      }
    }
    return '';
  }

  static String _readString(dynamic value) {
    return value is String ? value.trim() : '';
  }

  static int? _readNonNegativeInteger(dynamic value) {
    int? parsed;
    if (value is int) {
      parsed = value;
    } else if (value is num && value.isFinite && value == value.roundToDouble()) {
      parsed = value.toInt();
    } else if (value is String) {
      parsed = int.tryParse(value.trim());
    }

    return parsed != null && parsed >= 0 ? parsed : null;
  }
}
