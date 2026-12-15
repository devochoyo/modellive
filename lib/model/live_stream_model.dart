import 'participant_model.dart';
import 'user_model.dart';

// The text box the host shows on top of the video. [x] and [y] (0 to 1) say
// where it sits inside the free space of the video area.
class LiveOverlay {
  final String text;
  final double x;
  final double y;

  const LiveOverlay({this.text = '', this.x = 0.5, this.y = 0.6});

  bool get isEmpty => text.trim().isEmpty;

  factory LiveOverlay.fromJson(dynamic json) {
    if (json is! Map) return const LiveOverlay();
    double axis(dynamic v, double fallback) =>
        v is num ? v.toDouble().clamp(0.0, 1.0) : fallback;
    return LiveOverlay(
      text: json['text'] is String ? json['text'] : '',
      x: axis(json['x'], 0.5),
      y: axis(json['y'], 0.6),
    );
  }
}

// A live stream. The same model is used for the Home feed, stream details,
// create/join responses and the small "live_stream" object in a public profile.
class LiveStreamModel {
  final int id;
  final String? title;
  final String? status; // "created", "live", ...
  final int? likeCount;
  final int viewerCount;
  final String? viewerCountDisplay; // e.g. "1K"
  final int? maxParticipants;
  final DateTime? startedAt;
  final UserModel? host;
  final List<ParticipantModel> participants; // only in stream details
  final LiveOverlay overlay; // the host's text box

  // Only returned by the create/join responses (next to "stream").
  final String? role; // "host", "guest" or "viewer"
  final String? roomId; // VideoSDK room id
  final String? participantId; // VideoSDK participantId
  final String? token; // VideoSDK token
  final bool muted; // only in the join response: the host muted this person

  LiveStreamModel({
    required this.id,
    this.title,
    this.status,
    this.likeCount,
    required this.viewerCount,
    this.viewerCountDisplay,
    this.maxParticipants,
    this.startedAt,
    this.host,
    this.participants = const [],
    this.overlay = const LiveOverlay(),
    this.role,
    this.roomId,
    this.participantId,
    this.token,
    this.muted = false,
  });

  // Use this for a plain "stream" object.
  factory LiveStreamModel.fromJson(Map<String, dynamic> json) {
    List<ParticipantModel> participantList = [];
    if (json['participants'] != null) {
      for (var item in json['participants']) {
        participantList.add(ParticipantModel.fromJson(item));
      }
    }

    return LiveStreamModel(
      id: json['id'],
      title: json['title'],
      status: json['status'],
      likeCount: json['like_count'],
      viewerCount: json['viewer_count'] ?? 0,
      viewerCountDisplay: json['viewer_count_display'],
      maxParticipants: json['max_participants'],
      startedAt:
          json['started_at'] == null ? null : DateTime.parse(json['started_at']),
      host: json['host'] == null ? null : UserModel.fromJson(json['host']),
      participants: participantList,
      overlay: LiveOverlay.fromJson(json['overlay']),
    );
  }

  // Use this for the create/join response:
  // { "stream": {...}, "role": ..., "room_id": ..., "participant_id": ..., "token": ... }
  factory LiveStreamModel.fromJoinResponse(Map<String, dynamic> json) {
    LiveStreamModel stream = LiveStreamModel.fromJson(json['stream']);
    return LiveStreamModel(
      id: stream.id,
      title: stream.title,
      status: stream.status,
      likeCount: stream.likeCount,
      viewerCount: stream.viewerCount,
      viewerCountDisplay: stream.viewerCountDisplay,
      maxParticipants: stream.maxParticipants,
      startedAt: stream.startedAt,
      host: stream.host,
      participants: stream.participants,
      overlay: stream.overlay,
      role: json['role'],
      roomId: json['room_id'],
      participantId: json['participant_id'],
      token: json['token'],
      muted: json['muted'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'status': status,
      'like_count': likeCount,
      'viewer_count': viewerCount,
      'viewer_count_display': viewerCountDisplay,
      'max_participants': maxParticipants,
      'started_at': startedAt?.toUtc().toIso8601String(),
      'host': host?.toJson(),
      'participants': participants.map((p) => p.toJson()).toList(),
    };
  }
}
