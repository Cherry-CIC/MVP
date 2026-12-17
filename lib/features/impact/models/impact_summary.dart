class CharityImpact {
  final String charityId;
  final String name;
  final int amountMinor;

  const CharityImpact({
    required this.charityId,
    required this.name,
    required this.amountMinor,
  });

  static CharityImpact? tryFromJson(dynamic value) {
    if (value is! Map) {
      return null;
    }

    final charityId = value['charityId'];
    final amount = value['amount'];
    if (charityId is! String || charityId.isEmpty) {
      return null;
    }
    if (amount is! int || amount < 0) {
      return null;
    }

    final name = value['name'];
    return CharityImpact(
      charityId: charityId,
      name: name is String && name.trim().isNotEmpty ? name.trim() : 'Unknown charity',
      amountMinor: amount,
    );
  }
}

class ImpactBreakdown {
  final int totalMinor;
  final List<CharityImpact> byCharity;

  const ImpactBreakdown({
    required this.totalMinor,
    required this.byCharity,
  });

  static const ImpactBreakdown empty = ImpactBreakdown(totalMinor: 0, byCharity: []);

  bool get isEmpty =>
      totalMinor == 0 || byCharity.every((charity) => charity.amountMinor <= 0);

  static ImpactBreakdown fromJson(dynamic value) {
    if (value is! Map) {
      return empty;
    }

    final total = value['total'];
    final rawCharities = value['byCharity'];
    final byCharity = rawCharities is List
        ? rawCharities
              .map(CharityImpact.tryFromJson)
              .whereType<CharityImpact>()
              .toList(growable: false)
        : const <CharityImpact>[];

    return ImpactBreakdown(
      totalMinor: total is int && total >= 0 ? total : 0,
      byCharity: byCharity,
    );
  }
}

class ImpactSummary {
  final String currency;
  final bool visibleOnProfile;
  final ImpactBreakdown bought;
  final ImpactBreakdown sold;
  final ImpactBreakdown total;

  const ImpactSummary({
    required this.currency,
    this.visibleOnProfile = true,
    required this.bought,
    required this.sold,
    required this.total,
  });

  ImpactSummary copyWith({
    String? currency,
    bool? visibleOnProfile,
    ImpactBreakdown? bought,
    ImpactBreakdown? sold,
    ImpactBreakdown? total,
  }) {
    return ImpactSummary(
      currency: currency ?? this.currency,
      visibleOnProfile: visibleOnProfile ?? this.visibleOnProfile,
      bought: bought ?? this.bought,
      sold: sold ?? this.sold,
      total: total ?? this.total,
    );
  }

  static ImpactSummary? tryFromResponse(dynamic response) {
    if (response is! Map || response['success'] == false) {
      return null;
    }

    final data = response['data'];
    if (data is! Map) {
      return null;
    }

    final currency = data['currency'];
    final visible = data['visibleOnProfile'];
    return ImpactSummary(
      currency: currency is String && currency.isNotEmpty ? currency : 'GBP',
      visibleOnProfile: visible is bool ? visible : true,
      bought: ImpactBreakdown.fromJson(data['bought']),
      sold: ImpactBreakdown.fromJson(data['sold']),
      total: ImpactBreakdown.fromJson(data['total']),
    );
  }
}
