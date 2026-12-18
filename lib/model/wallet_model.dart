// The user's wallet balances.
class WalletModel {
  final int coins;
  final int flowers;
  final int diamonds;
  final int coinsTowardNextDiamond; // coins of received gifts not yet making a diamond
  // The gifts the user owns by code ({"flower": 3, "golden_crown": 1}). The
  // flower count is the same number as [flowers].
  final Map<String, int> gifts;

  WalletModel({
    required this.coins,
    required this.flowers,
    required this.diamonds,
    required this.coinsTowardNextDiamond,
    this.gifts = const {},
  });

  // How many gifts of all kinds the user owns.
  int get giftCount => gifts.values.fold(0, (sum, n) => sum + n);

  factory WalletModel.fromJson(Map<String, dynamic> json) {
    final gifts = <String, int>{};
    final raw = json['gifts'];
    if (raw is Map) {
      raw.forEach((key, value) {
        if (value is num) gifts[key.toString()] = value.toInt();
      });
    }
    return WalletModel(
      coins: json['coins'],
      flowers: json['flowers'],
      diamonds: json['diamonds'],
      coinsTowardNextDiamond: (json['coins_toward_next_diamond'] as num?)?.toInt() ?? 0,
      gifts: gifts,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'coins': coins,
      'flowers': flowers,
      'diamonds': diamonds,
      'coins_toward_next_diamond': coinsTowardNextDiamond,
      'gifts': gifts,
    };
  }
}
