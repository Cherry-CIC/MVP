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
  final String recipientTelephone;
  final String buyerEmail;

  DateTime? get confirmationDeadline => deliveredAt?.add(const Duration(hours: 48));

  bool canShowDeliveryReminder(DateTime now) =>
      deliveredAt != null && deliveryState == 'awaiting_confirmation' && confirmationDeadline?.isAfter(now) == true;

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
    this.recipientTelephone = '',
    this.buyerEmail = '',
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
      paymentState: _readString(json['paymentState']),
      trackingNumber: _readFirstString([json['trackingNumber'], shipment?['trackingNumber']]),
      trackingUrl: _readFirstString([json['trackingUrl'], shipment?['trackingUrl']]),
      carrier: _readFirstString([json['carrier'], shipment?['carrier']]),
      deliveryAddressSummary: _readString(json['deliveryAddressSummary']),
      createdAt: DateTime.tryParse(_readString(json['createdAt'])),
      shipmentStatus: _readString(shipment?['status']),
      shippingLabelAvailable: json['shippingLabelAvailable'] == true || shipment?['shippingLabelAvailable'] == true,
      recipientName: _readString(shipping?['name']),
      recipientTelephone: _readString(shipping?['telephone']),
      buyerEmail: _readString(json['email']),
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
    String? paymentState,
    String? trackingNumber,
    String? trackingUrl,
    String? carrier,
    String? deliveryAddressSummary,
    DateTime? createdAt,
    String? shipmentStatus,
    bool? shippingLabelAvailable,
    String? recipientName,
    String? recipientTelephone,
    String? buyerEmail,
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
      recipientTelephone: recipientTelephone ?? this.recipientTelephone,
      buyerEmail: buyerEmail ?? this.buyerEmail,
      deliveryState: deliveryState ?? this.deliveryState,
      deliveryLabel: deliveryLabel ?? this.deliveryLabel,
    );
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
