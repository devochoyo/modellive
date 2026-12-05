import 'package:flutter/material.dart';

import '../model/live_viewer_model.dart';
import '../model/participant_model.dart';
import '../model/user_model.dart';
import '../screens/colors.dart';
import '../service/api_service.dart';
import '../service/follow_service.dart';
import '../service/live_stream_service.dart';
import '../service/profile_service.dart';
import 'common_widgets.dart';

String _displayName(UserModel u) =>
    (u.fullName != null && u.fullName!.isNotEmpty) ? u.fullName! : u.username;

// Small card opened when someone taps a commenter (or a person in the viewer
// list): follow / unfollow, send a message, or open the full profile.
// The host passes inviteStreamId to also get an "Invite to Live" button that
// asks this person to join the stage.
Future<void> showLiveUserSheet(
  BuildContext context, {
  required UserModel user,
  int? myId,
  int? inviteStreamId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.darkSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => _LiveUserSheet(
        user: user, myId: myId, inviteStreamId: inviteStreamId),
  );
}

class _LiveUserSheet extends StatefulWidget {
  final UserModel user;
  final int? myId;
  final int? inviteStreamId;

  const _LiveUserSheet(
      {required this.user, required this.myId, this.inviteStreamId});

  @override
  State<_LiveUserSheet> createState() => _LiveUserSheetState();
}

class _LiveUserSheetState extends State<_LiveUserSheet> {
  bool? _following;
  int? _followers;
  bool _busy = false;
  bool _inviting = false;
  bool _invited = false;

  bool get _isMe => widget.myId != null && widget.myId == widget.user.id;

  @override
  void initState() {
    super.initState();
    _following = widget.user.isFollowing;
    _followers = widget.user.followersCount;
    if (!_isMe) _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      final profile =
          await ProfileService.getPublicProfile(userId: widget.user.id);
      if (!mounted) return;
      setState(() {
        _following = profile.isFollowing ?? false;
        _followers = profile.followersCount;
      });
    } catch (_) {
      if (mounted && _following == null) setState(() => _following = false);
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleFollow() async {
    if (_busy || _following == null) return;
    setState(() => _busy = true);
    try {
      final result = _following!
          ? await FollowService.unfollowUser(userId: widget.user.id)
          : await FollowService.followUser(userId: widget.user.id);
      if (!mounted) return;
      setState(() {
        _following = result['is_following'] as bool;
        _followers = result['followers_count'] as int?;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _snack(e is ApiException
          ? e.message
          : 'Could not update. Please try again.');
    }
  }

  Future<void> _invite() async {
    final streamId = widget.inviteStreamId;
    if (streamId == null || _inviting || _invited) return;
    setState(() => _inviting = true);
    try {
      await LiveStreamService.inviteViewer(
          streamId: streamId, userId: widget.user.id);
      if (!mounted) return;
      setState(() {
        _inviting = false;
        _invited = true;
      });
      _snack('Invitation sent to ${_displayName(widget.user)}.');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _inviting = false;
        // "You already invited this person" means it is waiting for them.
        if (e is ApiException && e.errorCode == 'invite_pending') {
          _invited = true;
        }
      });
      _snack(e is ApiException
          ? e.message
          : 'Could not send the invitation. Please try again.');
    }
  }

  void _openProfile() {
    final nav = Navigator.of(context);
    nav.pop();
    nav.pushNamed('/public-profile', arguments: widget.user);
  }

  void _openChat() {
    final nav = Navigator.of(context);
    nav.pop();
    nav.pushNamed('/individual-chat', arguments: widget.user);
  }

  @override
  Widget build(BuildContext context) {
    final name = _displayName(widget.user);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.softGrey.withOpacity(0.4),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: _openProfile,
              child: UserAvatar(
                  url: widget.user.avatarUrl, name: name, radius: 38),
            ),
            const SizedBox(height: 10),
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
            Text('@${widget.user.username}',
                style:
                    const TextStyle(color: AppColors.softGrey, fontSize: 13)),
            if (_followers != null) ...[
              const SizedBox(height: 4),
              Text('${formatCompactCount(_followers!)} followers',
                  style:
                      const TextStyle(color: AppColors.softGrey, fontSize: 12)),
            ],
            const SizedBox(height: 18),
            if (!_isMe)
              Row(
                children: [
                  Expanded(
                    child: _sheetButton(
                      label: _following == true ? 'Following' : 'Follow',
                      icon: _following == true
                          ? Icons.check_rounded
                          : Icons.person_add_alt_1_rounded,
                      filled: _following != true,
                      loading: _busy,
                      onTap: _toggleFollow,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _sheetButton(
                      label: 'Message',
                      icon: Icons.chat_bubble_rounded,
                      filled: false,
                      onTap: _openChat,
                    ),
                  ),
                ],
              ),
            if (!_isMe) const SizedBox(height: 10),
            if (!_isMe && widget.inviteStreamId != null) ...[
              SizedBox(
                width: double.infinity,
                child: _sheetButton(
                  label: _invited ? 'Invited' : 'Invite to Live',
                  icon: _invited
                      ? Icons.check_rounded
                      : Icons.group_add_rounded,
                  filled: !_invited,
                  loading: _inviting,
                  onTap: _invite,
                ),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(
              width: double.infinity,
              child: _sheetButton(
                label: 'View Profile',
                icon: Icons.person_rounded,
                filled: false,
                onTap: _openProfile,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sheetButton({
    required String label,
    required IconData icon,
    required bool filled,
    required VoidCallback onTap,
    bool loading = false,
  }) {
    return GestureDetector(
      onTap: loading ? null : onTap,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: filled ? AppColors.deepPink : Colors.transparent,
          borderRadius: BorderRadius.circular(23),
          border: Border.all(
              color: filled
                  ? AppColors.deepPink
                  : AppColors.softGrey.withOpacity(0.5)),
        ),
        child: Center(
          child: loading
              ? const TypingDots(color: AppColors.white, dotSize: 6)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, color: AppColors.white, size: 18),
                    const SizedBox(width: 6),
                    Text(label,
                        style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
        ),
      ),
    );
  }
}

// Host only: the people watching right now.
Future<void> showViewersSheet(
  BuildContext context, {
  required int streamId,
  int? myId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.darkSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => _ViewersSheet(streamId: streamId, myId: myId),
  );
}

class _ViewersSheet extends StatefulWidget {
  final int streamId;
  final int? myId;

  const _ViewersSheet({required this.streamId, required this.myId});

  @override
  State<_ViewersSheet> createState() => _ViewersSheetState();
}

class _ViewersSheetState extends State<_ViewersSheet> {
  List<LiveViewerModel>? _viewers;
  String? _error;
  final Set<int> _inviting = {}; // invitations being sent right now

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _error = null;
      _viewers = null;
    });
    try {
      final viewers =
          await LiveStreamService.getViewerList(streamId: widget.streamId);
      if (!mounted) return;
      setState(() => _viewers = viewers);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is ApiException
          ? e.message
          : 'Could not load the viewers.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.6;
    return SafeArea(
      child: SizedBox(
        height: height,
        child: Column(
          children: [
            const SizedBox(height: 14),
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.softGrey.withOpacity(0.4),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _viewers == null
                          ? 'Viewers'
                          : 'Viewers (${_viewers!.length})',
                      style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh_rounded,
                        color: AppColors.softGrey),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildList()),
          ],
        ),
      ),
    );
  }

  Future<void> _invite(LiveViewerModel viewer) async {
    final id = viewer.user.id;
    if (_inviting.contains(id)) return;
    setState(() => _inviting.add(id));
    String? failure;
    bool invited = false;
    try {
      await LiveStreamService.inviteViewer(
          streamId: widget.streamId, userId: id);
      invited = true;
    } catch (e) {
      if (e is ApiException && e.errorCode == 'invite_pending') {
        invited = true; // it is already waiting for them
      }
      failure = e is ApiException
          ? e.message
          : 'Could not send the invitation. Please try again.';
    }
    if (!mounted) return;
    setState(() {
      _inviting.remove(id);
      if (invited) {
        final list = _viewers;
        if (list != null) {
          final i = list.indexWhere((v) => v.user.id == id);
          if (i >= 0) {
            list[i] = LiveViewerModel(
                user: list[i].user, role: list[i].role, invited: true);
          }
        }
      }
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(failure ??
              'Invitation sent to ${_displayName(viewer.user)}.')));
  }

  // Invite button, "Invited" while waiting, or "On stage" for a guest.
  Widget _inviteAction(LiveViewerModel viewer) {
    if (viewer.isGuest) {
      return const Text('On stage',
          style: TextStyle(color: AppColors.softGrey, fontSize: 12));
    }
    final busy = _inviting.contains(viewer.user.id);
    final invited = viewer.invited;
    return GestureDetector(
      onTap: (busy || invited) ? null : () => _invite(viewer),
      child: Container(
        width: 78,
        height: 32,
        decoration: BoxDecoration(
          color: invited ? Colors.transparent : AppColors.deepPink,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: invited
                  ? AppColors.softGrey.withOpacity(0.5)
                  : AppColors.deepPink),
        ),
        child: Center(
          child: busy
              ? const TypingDots(color: AppColors.white, dotSize: 4)
              : Text(invited ? 'Invited' : 'Invite',
                  style: TextStyle(
                      color: invited ? AppColors.softGrey : AppColors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold)),
        ),
      ),
    );
  }

  Widget _buildList() {
    if (_error != null) {
      return Center(
        child: Text(_error!,
            style: const TextStyle(color: AppColors.softGrey)),
      );
    }
    final viewers = _viewers;
    if (viewers == null) {
      return const Center(
          child: TypingDots(color: AppColors.primaryPink, dotSize: 8));
    }
    if (viewers.isEmpty) {
      return const Center(
        child: Text('Nobody is watching yet.',
            style: TextStyle(color: AppColors.softGrey)),
      );
    }
    return ListView.builder(
      itemCount: viewers.length,
      itemBuilder: (context, index) {
        final viewer = viewers[index];
        final user = viewer.user;
        final name = _displayName(user);
        return ListTile(
          leading: UserAvatar(url: user.avatarUrl, name: name, radius: 20),
          trailing: _inviteAction(viewer),
          title: Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: AppColors.white, fontWeight: FontWeight.w600)),
          subtitle: Text('@${user.username}',
              style: const TextStyle(color: AppColors.softGrey, fontSize: 12)),
          onTap: () => showLiveUserSheet(context,
              user: user, myId: widget.myId, inviteStreamId: widget.streamId),
        );
      },
    );
  }
}

// Host: opened when the host taps a guest's video tile. Everything the host
// can do with that guest in one place (the tiles are too small for buttons).
Future<void> showGuestActionsSheet(
  BuildContext context, {
  required ParticipantModel guest,
  required bool muted,
  required VoidCallback onSendFlowers,
  required VoidCallback onToggleMute,
  required VoidCallback onRemove,
  required VoidCallback onViewProfile,
}) {
  final name = (guest.fullName != null && guest.fullName!.isNotEmpty)
      ? guest.fullName!
      : guest.username;
  Widget action(
      {required IconData icon,
      required String label,
      required VoidCallback onTap,
      Color? color}) {
    return ListTile(
      leading: Icon(icon, color: color ?? AppColors.white),
      title: Text(label,
          style: TextStyle(
              color: color ?? AppColors.white, fontWeight: FontWeight.w600)),
      onTap: () {
        Navigator.of(context).pop();
        onTap();
      },
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.darkSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (_) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: AppColors.softGrey.withOpacity(0.4),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(height: 14),
            UserAvatar(url: guest.avatarUrl, name: name, radius: 30),
            const SizedBox(height: 8),
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold)),
            Text('@${guest.username}',
                style:
                    const TextStyle(color: AppColors.softGrey, fontSize: 12)),
            const SizedBox(height: 6),
            action(
                icon: Icons.local_florist_rounded,
                label: 'Send flowers',
                onTap: onSendFlowers),
            action(
                icon: muted ? Icons.mic_rounded : Icons.mic_off_rounded,
                label: muted ? 'Unmute microphone' : 'Mute microphone',
                onTap: onToggleMute),
            action(
                icon: Icons.person_rounded,
                label: 'View profile',
                onTap: onViewProfile),
            action(
                icon: Icons.logout_rounded,
                label: 'Remove from stage',
                color: AppColors.deepPink,
                onTap: onRemove),
          ],
        ),
      ),
    ),
  );
}

// Floating card that offers to go back to a live stream that is still running
// (for example after the host left the app without ending it).
class RejoinLiveCard extends StatelessWidget {
  final String? title;
  final bool busy;
  final VoidCallback onRejoin;
  final VoidCallback onEnd;

  const RejoinLiveCard({
    super.key,
    required this.title,
    required this.busy,
    required this.onRejoin,
    required this.onEnd,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: AppColors.darkSurface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.primaryPink.withOpacity(0.8)),
          boxShadow: [
            BoxShadow(
                color: AppColors.primaryPink.withOpacity(0.3), blurRadius: 16),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.primaryPink,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text('LIVE',
                  style: TextStyle(
                      color: AppColors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Your live stream is still running',
                      style: TextStyle(
                          color: AppColors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold)),
                  Text(
                    (title != null && title!.isNotEmpty)
                        ? title!
                        : 'Rejoin it before it ends automatically.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(color: AppColors.softGrey, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (busy)
              const SizedBox(
                  width: 40,
                  child: TypingDots(color: AppColors.white, dotSize: 5))
            else ...[
              GestureDetector(
                onTap: onEnd,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Text('End',
                      style: TextStyle(
                          color: AppColors.softGrey,
                          fontWeight: FontWeight.bold)),
                ),
              ),
              GestureDetector(
                onTap: onRejoin,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.deepPink,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Text('Rejoin',
                      style: TextStyle(
                          color: AppColors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
