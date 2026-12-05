import 'user_model.dart';

// The host asking a viewer to join the stage. The viewer answers with
// Accept or Reject.
class LiveInviteModel {
  final int id;
  final int streamId;
  final String status; // pending | accepted | rejected | cancelled
  final String? title;
  final UserModel? host;
  final int expiresIn; // seconds left to answer

  LiveInviteModel({
    required this.id,
    required this.streamId,
    required this.status,
    this.title,
    this.host,
    this.expiresIn = 60,
  });

  factory LiveInviteModel.fromJson(Map<String, dynamic> json) {
    return LiveInviteModel(
      id: json['id'],
      streamId: json['stream_id'],
      status: json['status'] ?? 'pending',
      title: json['title'],
      host: json['host'] == null
          ? null
          : UserModel.fromJson(Map<String, dynamic>.from(json['host'])),
      expiresIn: (json['expires_in'] as num?)?.toInt() ?? 60,
    );
  }
}
