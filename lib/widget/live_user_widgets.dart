import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/live_stream_model.dart';
import '../model/live_viewer_model.dart';
import '../model/participant_model.dart';
import '../model/user_model.dart';
import '../screens/colors.dart';
import '../service/api_service.dart';
import '../service/follow_service.dart';
import '../service/live_stream_service.dart';
import '../service/phone_filter.dart';
import '../service/profile_service.dart';
import 'common_widgets.dart';

String _displayName(UserModel u) =>
    u.username;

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

// Host: long-press on a guest's video. Asks whether this guest takes the big
// picture ([featured] false) or gives it back ([featured] true). Returns true
// when the host confirmed.
Future<bool> showFullScreenChoice(
  BuildContext context, {
  required String name,
  required bool featured,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.darkSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text(featured ? 'Remove from full screen' : 'Give full screen',
          style: const TextStyle(
              color: AppColors.white, fontWeight: FontWeight.bold)),
      content: Text(
          featured
              ? 'Everyone goes back to their usual place, with you in the big picture.'
              : '$name takes the big picture and you take their place.',
          style: const TextStyle(color: AppColors.softGrey, height: 1.4)),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.softGrey))),
        TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(featured ? 'Remove' : 'Give',
                style: const TextStyle(
                    color: AppColors.primaryPink,
                    fontWeight: FontWeight.bold))),
      ],
    ),
  );
  return ok == true;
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
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Press and hold a person for more options',
                    style: TextStyle(color: AppColors.softGrey, fontSize: 12)),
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
          onTap: () => showLiveUserSheet(context,
              user: user, myId: widget.myId, inviteStreamId: widget.streamId),
          onLongPress: () => showPersonOptions(
            context,
            streamId: widget.streamId,
            userId: user.id,
            name: name,
            onBlocked: () {
              if (!mounted) return;
              setState(() => _viewers?.removeWhere((v) => v.user.id == user.id));
            },
          ),
        );
      },
    );
  }
}

// Host: long-press on a person (a row of the viewers list or a guest) ->
// Report (a written report to the admin) or "Block from my lives" (they are
// removed from this live now and the two of them never see each other again).
Future<void> showPersonOptions(
  BuildContext context, {
  required int streamId,
  required int userId,
  required String name,
  VoidCallback? onBlocked,
}) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: AppColors.darkSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetContext) => SafeArea(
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
            const SizedBox(height: 12),
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            ListTile(
              leading: const Icon(Icons.flag_outlined, color: AppColors.gold),
              title: const Text('Report',
                  style: TextStyle(
                      color: AppColors.white, fontWeight: FontWeight.w600)),
              onTap: () => Navigator.of(sheetContext).pop('report'),
            ),
            ListTile(
              leading:
                  const Icon(Icons.block_rounded, color: AppColors.deepPink),
              title: const Text('Block from my lives',
                  style: TextStyle(
                      color: AppColors.deepPink, fontWeight: FontWeight.w600)),
              onTap: () => Navigator.of(sheetContext).pop('block'),
            ),
          ],
        ),
      ),
    ),
  );
  if (!context.mounted || choice == null) return;
  if (choice == 'report') {
    await showReportLiveDialog(context,
        streamId: streamId, reportedUserId: userId, reportedName: name);
    return;
  }
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: AppColors.darkSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Text('Block $name?',
          style: const TextStyle(
              color: AppColors.white, fontWeight: FontWeight.bold)),
      content: Text(
          'They are removed from your live now. You and $name will never see each other again: lives, profiles and messages.',
          style: const TextStyle(color: AppColors.softGrey, height: 1.4)),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.softGrey))),
        TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Block',
                style: TextStyle(
                    color: AppColors.deepPink, fontWeight: FontWeight.bold))),
      ],
    ),
  );
  if (confirmed != true) return;
  String message = '$name is blocked.';
  try {
    await LiveStreamService.blockPerson(streamId: streamId, userId: userId);
    onBlocked?.call();
  } catch (e) {
    message = e is ApiException
        ? e.message
        : 'Could not block $name. Please try again.';
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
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
  VoidCallback? onReportOrBlock,
}) {
  final name = guest.username;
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
            const SizedBox(height: 6),
            action(
                icon: Icons.local_florist_rounded,
                label: 'Send a gift',
                onTap: onSendFlowers),
            action(
                icon: muted ? Icons.mic_rounded : Icons.mic_off_rounded,
                label: muted ? 'Unmute microphone' : 'Mute microphone',
                onTap: onToggleMute),
            action(
                icon: Icons.person_rounded,
                label: 'View profile',
                onTap: onViewProfile),
            if (onReportOrBlock != null)
              action(
                  icon: Icons.flag_outlined,
                  label: 'Report or block',
                  onTap: onReportOrBlock),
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
// Full error text, so it can be screenshotted or copied.
Future<void> showCameraError(BuildContext context, Object error) {
  final text = error.toString().replaceFirst('Exception: ', '');
  return showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      backgroundColor: AppColors.darkSurface,
      title: const Text('Camera flip error',
          style: TextStyle(color: AppColors.white)),
      content: SingleChildScrollView(
        child: SelectableText(text,
            style: const TextStyle(color: AppColors.white, fontSize: 12)),
      ),
      actions: [
        TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: text)),
            child: const Text('Copy')),
        TextButton(
            onPressed: () => Navigator.of(dialog).pop(),
            child: const Text('Close')),
      ],
    ),
  );
}

// The red warning an admin sends to the host after a report.
Future<void> showLiveWarning(BuildContext context, String? message) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialog) => Dialog(
      backgroundColor: const Color(0xFF3A0D12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: Color(0xFFDC2626), width: 3),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.warning_amber_rounded,
                color: Color(0xFFDC2626), size: 80),
            const SizedBox(height: 12),
            const Text('Your live was reported',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: AppColors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text(
                message ??
                    'An admin has sent you a warning. Keep your stream within the rules, or your live may be ended.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFFECACA), height: 1.4)),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.white,
                  foregroundColor: const Color(0xFFDC2626)),
              onPressed: () => Navigator.of(dialog).pop(),
              child: const Text('I understand'),
            ),
          ],
        ),
      ),
    ),
  );
}

// A guest tapped another guest: gift, mute, or ask them to unmute.
Future<void> showPeerSheet(BuildContext context,
    {required String name,
    required VoidCallback onGift,
    required void Function(String action) onMic}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.darkSurface,
    builder: (sheet) {
      Widget row(IconData icon, String label, VoidCallback run) => ListTile(
            leading: Icon(icon, color: AppColors.white),
            title: Text(label, style: const TextStyle(color: AppColors.white)),
            onTap: () {
              Navigator.of(sheet).pop();
              run();
            },
          );
      return SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          row(Icons.card_giftcard_rounded, 'Send a gift to $name', onGift),
          row(Icons.mic_off_rounded, 'Mute', () => onMic('mute')),
          row(Icons.mic_rounded, 'Ask to unmute', () => onMic('ask')),
        ]),
      );
    },
  );
}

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

// ---------------------------------------------------------------------------
// Report a live to the admin
// ---------------------------------------------------------------------------

// A pop-up with a reason, a description and "Submit report". After sending it
// turns into a green check with "Report sent" and closes by itself.
//
// The host can also report one person of the live: pass [reportedUserId] (and
// [reportedName] for the title); the report then names that person.
Future<void> showReportLiveDialog(BuildContext context,
    {required int streamId, int? reportedUserId, String? reportedName}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 300),
    pageBuilder: (_, __, ___) => _ReportLiveDialog(
        streamId: streamId,
        reportedUserId: reportedUserId,
        reportedName: reportedName),
    transitionBuilder: (_, animation, __, child) {
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(
            scale: Tween<double>(begin: 0.88, end: 1).animate(curved),
            child: child),
      );
    },
  );
}

class _ReportLiveDialog extends StatefulWidget {
  final int streamId;
  final int? reportedUserId;
  final String? reportedName;
  const _ReportLiveDialog(
      {required this.streamId, this.reportedUserId, this.reportedName});

  @override
  State<_ReportLiveDialog> createState() => _ReportLiveDialogState();
}

class _ReportLiveDialogState extends State<_ReportLiveDialog>
    with SingleTickerProviderStateMixin {
  static const List<List<String>> _reasons = [
    ['nudity', 'Nudity'],
    ['harassment', 'Harassment'],
    ['scam', 'Scam'],
    ['violence', 'Violence'],
    ['underage', 'Underage'],
    ['other', 'Other'],
  ];

  final _details = TextEditingController();
  late final AnimationController _check = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  String _reason = 'nudity';
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    _check.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending) return;
    final text = _details.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Please tell us what happened.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      if (widget.reportedUserId != null) {
        await LiveStreamService.reportPerson(
            streamId: widget.streamId,
            userId: widget.reportedUserId!,
            reason: _reason,
            details: text);
      } else {
        await LiveStreamService.reportLiveStream(
            streamId: widget.streamId, reason: _reason, details: text);
      }
      if (!mounted) return;
      setState(() {
        _sending = false;
        _sent = true;
      });
      _check.forward();
      await Future<void>.delayed(const Duration(milliseconds: 2400));
      if (mounted) Navigator.of(context).maybePop();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = 'Could not send your report. Please try again.';
      });
    }
  }

  Widget _chip(List<String> reason) {
    final selected = _reason == reason[0];
    return GestureDetector(
      onTap: () => setState(() => _reason = reason[0]),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryPink.withOpacity(0.18)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected
                ? AppColors.primaryPink
                : AppColors.softGrey.withOpacity(0.35),
          ),
        ),
        child: Text(reason[1],
            style: TextStyle(
                color: selected ? AppColors.white : AppColors.softGrey,
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal)),
      ),
    );
  }

  Widget _form() {
    return Column(
      key: const ValueKey('form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.flag_outlined, color: AppColors.gold, size: 24),
            const SizedBox(width: 10),
            Text(
                widget.reportedName == null
                    ? 'Report this live'
                    : 'Report ${widget.reportedName}',
                style: TextStyle(
                    color: AppColors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 6),
        const Text('Only the admin sees your report.',
            style: TextStyle(color: AppColors.softGrey, fontSize: 14)),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final r in _reasons) _chip(r)],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _details,
          maxLines: 4,
          maxLength: 500,
          style: const TextStyle(color: AppColors.white, fontSize: 15),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          decoration: InputDecoration(
            hintText: 'Tell us what happened...',
            hintStyle: const TextStyle(color: AppColors.softGrey),
            counterStyle:
                const TextStyle(color: AppColors.softGrey, fontSize: 11),
            filled: true,
            fillColor: AppColors.darkBackground,
            contentPadding: const EdgeInsets.all(14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide:
                  BorderSide(color: AppColors.softGrey.withOpacity(0.25)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide:
                  BorderSide(color: AppColors.softGrey.withOpacity(0.25)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.primaryPink),
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 4),
          Text(_error!,
              style: TextStyle(color: Colors.red.shade300, fontSize: 13)),
        ],
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _sending ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryPink,
              disabledBackgroundColor: AppColors.primaryPink,
              foregroundColor: AppColors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25)),
            ),
            child: _sending
                ? const TypingDots(color: AppColors.white)
                : const Text('Submit report',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ),
        Center(
          child: TextButton(
            onPressed: _sending ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.softGrey, fontSize: 15)),
          ),
        ),
      ],
    );
  }

  Widget _done() {
    final pop = CurvedAnimation(parent: _check, curve: Curves.elasticOut);
    return Padding(
      key: const ValueKey('done'),
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ScaleTransition(
            scale: pop,
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF22C55E).withOpacity(0.16),
              ),
              child: Center(
                child: Container(
                  width: 78,
                  height: 78,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF22C55E),
                  ),
                  child: const Icon(Icons.check_rounded,
                      color: Colors.white, size: 48),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Report sent',
              style: TextStyle(
                  color: AppColors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const Text(
            'Thank you. The admin has been notified and will review it.',
            textAlign: TextAlign.center,
            style:
                TextStyle(color: AppColors.softGrey, fontSize: 15, height: 1.4),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 22),
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
            constraints: const BoxConstraints(maxWidth: 400),
            decoration: BoxDecoration(
              color: AppColors.darkSurface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                  color: AppColors.primaryPink.withOpacity(0.35)),
            ),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: _sent ? _done() : _form(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The host writes the text shown on the live video
// ---------------------------------------------------------------------------

// Bottom sheet with the text field. Returns the saved overlay, or null when
// the sheet was closed without saving.
Future<LiveOverlay?> showOverlayEditor(
  BuildContext context, {
  required int streamId,
  required String initialText,
}) {
  return showModalBottomSheet<LiveOverlay>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) =>
        _OverlayEditor(streamId: streamId, initialText: initialText),
  );
}

class _OverlayEditor extends StatefulWidget {
  final int streamId;
  final String initialText;
  const _OverlayEditor({required this.streamId, required this.initialText});

  @override
  State<_OverlayEditor> createState() => _OverlayEditorState();
}

class _OverlayEditorState extends State<_OverlayEditor> {
  static const int _maxLength = 100;
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialText);
  bool _saving = false;
  String? _serverError;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _hasPhone => PhoneFilter.containsPhoneNumber(_controller.text);

  Future<void> _save(String text) async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _serverError = null;
    });
    try {
      final overlay = await LiveStreamService.updateOverlay(
          streamId: widget.streamId, text: text);
      if (!mounted) return;
      Navigator.pop(context, overlay);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _serverError = e.errorCode == 'phone_not_allowed'
            ? 'Phone numbers are not allowed.'
            : e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _serverError = 'Could not save the text. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final length = _controller.text.characters.length;
    final phone = _hasPhone;
    final canShow = !_saving && !phone && _controller.text.trim().isNotEmpty;
    final error = phone ? 'Phone numbers are not allowed.' : _serverError;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: EdgeInsets.fromLTRB(
            18, 12, 18, 16 + MediaQuery.of(context).viewPadding.bottom),
        decoration: const BoxDecoration(
          color: AppColors.darkSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.softGrey.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text('Text on your live',
                style: TextStyle(
                    color: AppColors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text(
                'Everyone watching sees it on the video. Drag it to move it.',
                style: TextStyle(color: AppColors.softGrey, fontSize: 13)),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              autofocus: true,
              maxLines: 3,
              minLines: 2,
              inputFormatters: [LengthLimitingTextInputFormatter(_maxLength)],
              onChanged: (_) => setState(() => _serverError = null),
              style: const TextStyle(color: AppColors.white, fontSize: 15),
              decoration: InputDecoration(
                hintText: 'Write something for your viewers...',
                hintStyle: const TextStyle(color: AppColors.softGrey),
                filled: true,
                fillColor: AppColors.darkBackground,
                contentPadding: const EdgeInsets.all(14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: AppColors.primaryPink),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Text(
                      error ?? 'Phone numbers are not allowed.',
                      key: ValueKey(error != null),
                      style: TextStyle(
                          color: error != null
                              ? Colors.red.shade300
                              : AppColors.softGrey,
                          fontSize: 12.5),
                    ),
                  ),
                ),
                Text('$length/$_maxLength',
                    style: const TextStyle(
                        color: AppColors.softGrey, fontSize: 12.5)),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (widget.initialText.trim().isNotEmpty) ...[
                  Expanded(
                    child: SizedBox(
                      height: 50,
                      child: OutlinedButton(
                        onPressed: _saving ? null : () => _save(''),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.white,
                          side: BorderSide(
                              color: AppColors.softGrey.withOpacity(0.4)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25)),
                        ),
                        child: const Text('Remove text'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: canShow ? () => _save(_controller.text) : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPink,
                        disabledBackgroundColor:
                            AppColors.primaryPink.withOpacity(0.35),
                        foregroundColor: AppColors.white,
                        disabledForegroundColor: Colors.white70,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(25)),
                      ),
                      child: _saving
                          ? const TypingDots(color: AppColors.white)
                          : const Text('Show on live',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
