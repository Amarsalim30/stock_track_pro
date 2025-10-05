import 'package:json_annotation/json_annotation.dart';
import 'package:hive/hive.dart';

part 'product.g.dart';

@HiveType(typeId: 0)
@JsonSerializable()
class Product {
  @HiveField(0)
  final String id;

  @HiveField(1)
  final String name;

  @HiveField(2)
  final String? description;

  @HiveField(3)
  final String? category;


  @HiveField(4)
  final String? barcode;

  @HiveField(5)
  final double costPrice;

  @HiveField(6)
  final double sellingPrice;

  @HiveField(7)
  final String? unit;

  @HiveField(8)
  final DateTime createdAt;

  @HiveField(9)
  final DateTime updatedAt;

  // ✅ Derived helper for UI — fallback to ID if no barcode
  String get displayCode => barcode ?? id;

  Product({
    required this.id,
    required this.name,
    this.description,
    this.category,
    this.barcode,
    required this.costPrice,
    required this.sellingPrice,
    this.unit,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Product.fromJson(Map<String, dynamic> json) =>
      _$ProductFromJson(json);
  Map<String, dynamic> toJson() => _$ProductToJson(this);

  Map<String, dynamic> toMap() => toJson();
  factory Product.fromMap(Map<String, dynamic> map) => Product.fromJson(map);
}
