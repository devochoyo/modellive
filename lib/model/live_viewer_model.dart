import 'user_model.dart';

// A person in the host's viewers list.
class LiveViewerModel {
  final UserModel user;
  final String role; // "viewer" or "guest"
  final bool invited; // an invitation is waiting for their answer

  LiveViewerModel({
    required this.user,
    required this.role,
    this.invited = false,
  });

  bool get isGuest => role == 'guest';

  factory LiveViewerModel.fromJson(Map<String, dynamic> json) {
    return LiveViewerModel(
      user: UserModel.fromJson(json),
      role: json['role'] ?? 'viewer',
      invited: json['invited'] == true,
    );
  }
}
