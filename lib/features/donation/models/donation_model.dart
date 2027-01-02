import 'package:json_annotation/json_annotation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cherry_mvp/core/models/product.dart';

part 'donation_model.g.dart';

// TODO why do we have this model and the Product model as well? One seems redundant
@JsonSerializable()
class DonationRequest {
  final String name;
  final String description;
  final String categoryId;
  @JsonKey(includeIfNull: false)
  final String? subcategoryId;
  @JsonKey(includeIfNull: false)
  final String? categoryConfirmation;
  final String charityId;
  final String quality;
  final String size;
  @JsonKey(name: 'postageSize')
  final String postageSizeId;
  @JsonKey(name: 'product_images')
  final List<String>? productImages;
  final double donation;
  final double price;
  final int likes;
  final int number;

  @JsonKey(includeFromJson: false, includeToJson: false)
  final List<XFile>? localImages;

  DonationRequest({
    required this.name,
    required this.description,
    required this.categoryId,
    this.subcategoryId,
    this.categoryConfirmation,
    required this.charityId,
    required this.quality,
    required this.size,
    required this.postageSizeId,
    required this.donation,
    required this.price,
    this.productImages,
    this.likes = 0,
    this.number = 1,
    this.localImages,
  });

  factory DonationRequest.fromJson(Map<String, dynamic> json) => _$DonationRequestFromJson(json);

  Map<String, dynamic> toJson() {
    final json = _$DonationRequestToJson(this);
    // POST accepts an omitted description, but rejects a blank one.
    if (subcategoryId != null && description.isEmpty) json.remove('description');
    return json;
  }

  DonationRequest copyWith({
    String? name,
    String? description,
    String? categoryId,
    String? charityId,
    String? quality,
    String? size,
    String? postageSizeId,
    double? donation,
    double? price,
    List<String>? productImages,
    int? likes,
    int? number,
    List<XFile>? localImages,
  }) {
    return DonationRequest(
      name: name ?? this.name,
      description: description ?? this.description,
      categoryId: categoryId ?? this.categoryId,
      subcategoryId: subcategoryId,
      categoryConfirmation: categoryConfirmation,
      charityId: charityId ?? this.charityId,
      quality: quality ?? this.quality,
      size: size ?? this.size,
      postageSizeId: postageSizeId ?? this.postageSizeId,
      donation: donation ?? this.donation,
      price: price ?? this.price,
      productImages: productImages ?? this.productImages,
      likes: likes ?? this.likes,
      number: number ?? this.number,
      localImages: localImages ?? this.localImages,
    );
  }
}

@JsonSerializable()
class DonationResponse {
  final bool success;
  final String message;
  final Product data;

  DonationResponse({
    required this.success,
    required this.message,
    required this.data,
  });

  factory DonationResponse.fromJson(Map<String, dynamic> json) => _$DonationResponseFromJson(json);

  Map<String, dynamic> toJson() => _$DonationResponseToJson(this);

  String get id => data.id;
  String? get createdAt => data.createdAt;
}
