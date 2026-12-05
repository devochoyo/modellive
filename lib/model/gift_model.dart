// A flower gift sent during a live stream.
class GiftModel {
  final int id;
  final int streamId;
  final int senderId;
  final int recipientId;
  final int quantity; // how many items
  final String item; // "flower", "golden_crown", ...
  final int flowersSpent; // flowers this gift cost
  final int diamondsEarned; // diamonds the recipient earned from this gift
  final DateTime createdAt;

  GiftModel({
    required this.id,
    required this.streamId,
    required this.senderId,
    required this.recipientId,
    required this.quantity,
    this.item = 'flower',
    this.flowersSpent = 0,
    required this.diamondsEarned,
    required this.createdAt,
  });

  factory GiftModel.fromJson(Map<String, dynamic> json) {
    return GiftModel(
      id: json['id'],
      streamId: json['stream_id'],
      senderId: json['sender_id'],
      recipientId: json['recipient_id'],
      quantity: json['quantity'],
      item: (json['item'] ?? 'flower').toString(),
      flowersSpent: (json['flowers_spent'] as num?)?.toInt() ?? 0,
      diamondsEarned: json['diamonds_earned'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'stream_id': streamId,
      'sender_id': senderId,
      'recipient_id': recipientId,
      'quantity': quantity,
      'item': item,
      'flowers_spent': flowersSpent,
      'diamonds_earned': diamondsEarned,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }
}
