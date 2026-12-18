import 'package:uuid/uuid.dart';

import '../model/gift_item_model.dart';
import '../model/gift_model.dart';
import '../model/wallet_model.dart';
import 'api_service.dart';

class GiftService {
  // The gifts of the last successful load, so the sheet opens with the
  // pictures at once and refreshes in the background.
  static List<GiftItemModel>? cachedItems;

  // The gifts for the gift sheet and the Buy Gifts screen: the admin's price
  // in coins and how many of each the user owns. Falls back to the plain
  // flower when the list cannot be loaded.
  static Future<List<GiftItemModel>> getGiftItems() async {
    final response = await ApiService.get('/gifts/items');
    final list = <GiftItemModel>[];
    for (final item in response['data']['items']) {
      list.add(GiftItemModel.fromJson(Map<String, dynamic>.from(item)));
    }
    if (list.isEmpty) list.add(GiftItemModel.flower);
    cachedItems = list;
    return list;
  }

  // Adds gifts to the user's collection. [payWith] is "coins" (the gift's
  // price) or "diamonds" (the same value in diamonds). Returns the new wallet.
  static Future<WalletModel> buyGifts({
    required String itemCode,
    required int quantity,
    String payWith = 'coins',
  }) async {
    if (quantity < 1 || quantity > 10000) {
      throw ApiException('Quantity must be between 1 and 10000.',
          statusCode: 400);
    }
    final response = await ApiService.post('/purchases/gifts', body: {
      'item': itemCode,
      'quantity': quantity,
      'pay_with': payWith,
    });
    return WalletModel.fromJson(
        Map<String, dynamic>.from(response['data']['wallet']));
  }

  // Diamonds the user earned from gifts during one live (0 when none).
  static Future<int> getMyEarnings(int streamId) async {
    final response = await ApiService.get('/live/streams/$streamId/my-earnings');
    return (response['data']['diamonds_earned'] as num?)?.toInt() ?? 0;
  }

  // Sends a gift (the flower or another item) to the host or to a guest on
  // stage. The gifts the sender already owns are used first; the rest is paid in coins at the item's price.
  //
  // Every new gift gets a new request id. If the SAME gift is retried (for
  // example after a network error), pass the same [requestId] again so the
  // backend charges it only once. The flower animation arrives through
  // LiveStreamService.onFlower().
  //
  // Returns the gift, whether it was a duplicate, and the sender's new wallet.
  static Future<({GiftModel gift, bool duplicate, WalletModel wallet})>
      sendFlowerGift({
    required int streamId,
    required int recipientId,
    required int quantity,
    String? requestId,
    String itemCode = 'flower',
  }) async {
    if (quantity < 1 || quantity > 1000) {
      throw ApiException('Quantity must be between 1 and 1000.',
          statusCode: 400);
    }

    final response = await ApiService.post('/gifts/flowers', body: {
      'stream_id': streamId,
      'recipient_id': recipientId,
      'quantity': quantity,
      'item': itemCode,
      'request_id': requestId ?? const Uuid().v4(),
    });
    final data = response['data'] as Map<String, dynamic>;

    final bool duplicate = (data['duplicate'] as bool?) ?? false;
    final wallet =
        WalletModel.fromJson(Map<String, dynamic>.from(data['wallet'] as Map));
    final gift =
        GiftModel.fromJson(data['gift'] as Map<String, dynamic>);

    return (
      gift: gift,
      duplicate: duplicate,
      wallet: wallet,
    );
  }
}