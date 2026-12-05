// A person on the stage of a live stream (the host or a guest).
class ParticipantModel {
  final int id;
  final String username;
  final String? fullName;
  final String? avatarUrl;
  final String role; // "host" or "guest"
  final bool muted; // the host muted this person
  final int diamonds; // diamonds this person earned during this live (shown on the tile)

  ParticipantModel({
    required this.id,
    required this.username,
    this.fullName,
    this.avatarUrl,
    required this.role,
    this.muted = false,
    this.diamonds = 0,
  });

  ParticipantModel copyWith({bool? muted, int? diamonds}) {
    return ParticipantModel(
      id: id,
      username: username,
      fullName: fullName,
      avatarUrl: avatarUrl,
      role: role,
      muted: muted ?? this.muted,
      diamonds: diamonds ?? this.diamonds,
    );
  }

  factory ParticipantModel.fromJson(Map<String, dynamic> json) {
    return ParticipantModel(
      id: json['id'],
      username: json['username'],
      fullName: json['full_name'],
      avatarUrl: json['avatar_url'],
      role: json['role'],
      muted: json['muted'] == true,
      diamonds: (json['diamonds'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'full_name': fullName,
      'avatar_url': avatarUrl,
      'role': role,
      'muted': muted,
      'diamonds': diamonds,
    };
  }
}
