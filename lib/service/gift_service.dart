import 'package:uuid/uuid.dart';

import '../model/gift_item_model.dart';
import '../model/gift_model.dart';
import 'api_service.dart';

class GiftService {
  // The gifts of the last successful load, so the sheet opens with the
  // pictures at once and refreshes in the background.
  static List<GiftItemModel>? cachedItems;

  // The gifts for the gift sheet (admin prices). Falls back to the plain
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

  // Sends a gift (the flower or another item) to the host or to a guest on
  // stage. One item costs the item's flower price (see GiftItemModel).
  //
  // Every new gift gets a new request id. If the SAME gift is retried (for
  // example after a network error), pass the same [requestId] again so the
  // backend charges it only once. The flower animation arrives through
  // LiveStreamService.onFlower().
  //
  // Returns the gift, whether it was a duplicate, and the flowers you have left.
  static Future<({GiftModel gift, bool duplicate, int flowersLeft})>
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
    final int flowersLeft = (data['flowers_left'] as num).toInt();
    final gift =
        GiftModel.fromJson(data['gift'] as Map<String, dynamic>);

    return (
      gift: gift,
      duplicate: duplicate,
      flowersLeft: flowersLeft,
    );
  }
}