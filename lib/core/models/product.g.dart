// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'product.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Product _$ProductFromJson(Map<String, dynamic> json) => Product(
  id: json['id'] as String,
  userId: json['userId'] as String?,
  name: json['name'] as String,
  description: json['description'] as String,
  quality: json['quality'] as String,
  productImages: (json['product_images'] as List<dynamic>)
      .map((e) => e as String)
      .toList(),
  donation: Product._parseDouble(json['donation']),
  price: Product._parseDouble(json['price']),
  securityFee: Product._parseOptionalDouble(json['securityFee']),
  likes: Product._parseInt(json['likes']),
  number: Product._parseInt(json['number']),
  size: json['size'] as String,
  postageSizeId: json['postageSize'] as String,
  categoryId: json['categoryId'] as String?,
  subcategoryId: json['subcategoryId'] as String?,
  charityId: json['charityId'] as String?,
  createdAt: json['createdAt'] as String?,
  updatedAt: json['updatedAt'] as String?,
  status: Product._parseStatus(json['status']),
  category: json['category'] == null
      ? null
      : Category.fromJson(json['category'] as Map<String, dynamic>),
  charity: json['charity'] == null
      ? null
      : Charity.fromJson(json['charity'] as Map<String, dynamic>),
);

Map<String, dynamic> _$ProductToJson(Product instance) => <String, dynamic>{
  'userId': instance.userId,
  'id': instance.id,
  'name': instance.name,
  'description': instance.description,
  'quality': instance.quality,
  'product_images': instance.productImages,
  'donation': instance.donation,
  'price': instance.price,
  'securityFee': instance.securityFee,
  'likes': instance.likes,
  'number': instance.number,
  'size': instance.size,
  'postageSize': instance.postageSizeId,
  'categoryId': instance.categoryId,
  'subcategoryId': ?instance.subcategoryId,
  'charityId': instance.charityId,
  'createdAt': instance.createdAt,
  'updatedAt': instance.updatedAt,
  'status': instance.status,
  'category': instance.category,
  'charity': instance.charity,
};
