// One gift that can be sent in a live (flower, golden crown, ...).
// The admin sets the price; the picture is built into the app.
class GiftItemModel {
  final int id;
  final String code; // "flower", "golden_crown", "love_rocket", "diamond_ring"
  final String name;
  final int coinCost; // coins ONE of this gift costs (the admin sets it)
  final int owned; // how many the user already owns

  const GiftItemModel({
    required this.id,
    required this.code,
    required this.name,
    required this.coinCost,
    this.owned = 0,
  });

  GiftItemModel withOwned(int count) => GiftItemModel(
      id: id, code: code, name: name, coinCost: coinCost, owned: count);

  factory GiftItemModel.fromJson(Map<String, dynamic> json) {
    return GiftItemModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? 'flower').toString(),
      name: (json['name'] ?? 'Gift').toString(),
      coinCost: ((json['coin_cost'] as num?)?.toInt() ?? 2).clamp(1, 1000000),
      owned: (json['owned'] as num?)?.toInt() ?? 0,
    );
  }

  // Shown when the list cannot be loaded (the plain flower always works).
  static const GiftItemModel flower =
      GiftItemModel(id: 0, code: 'flower', name: 'Flower', coinCost: 2);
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
