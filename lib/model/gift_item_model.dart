// One gift that can be sent in a live (flower, golden crown, ...).
// The admin sets the price; the picture is built into the app.
class GiftItemModel {
  final int id;
  final String code; // "flower", "golden_crown", "love_rocket", "diamond_ring"
  final String name;
  final int flowerCost; // flowers needed to send ONE of this gift

  const GiftItemModel({
    required this.id,
    required this.code,
    required this.name,
    required this.flowerCost,
  });

  factory GiftItemModel.fromJson(Map<String, dynamic> json) {
    return GiftItemModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? 'flower').toString(),
      name: (json['name'] ?? 'Gift').toString(),
      flowerCost: ((json['flower_cost'] as num?)?.toInt() ?? 1).clamp(1, 1000000),
    );
  }

  // Shown when the list cannot be loaded (the plain flower always works).
  static const GiftItemModel flower =
      GiftItemModel(id: 0, code: 'flower', name: 'Flower', flowerCost: 1);
}

// The picture of a gift. Unknown codes use the flower.
String giftAssetFor(String code) {
  switch (code) {
    case 'golden_crown':
    case 'love_rocket':
    case 'diamond_ring':
      return 'asset/gifts/$code.png';
    default:
      return 'asset/flower.png';
  }
}
