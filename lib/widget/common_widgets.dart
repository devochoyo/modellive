import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:videosdk/videosdk.dart'
    show Participant, RTCVideoRenderer, RTCVideoView, RTCVideoViewObjectFit;

import '../model/comment_model.dart';
import '../model/gift_item_model.dart';
import '../model/live_stream_model.dart';
import '../model/participant_model.dart';
import '../model/user_model.dart';
import '../model/wallet_model.dart';
import '../screens/colors.dart';
import '../service/api_service.dart';
import '../service/diagnostics_service.dart';
import '../service/gift_service.dart';
import '../service/videosdk_service.dart';
import '../service/wallet_service.dart';

// Three rounded dots that bounce one after another (typing effect).
// Used instead of circular spinners everywhere in ModelLive.
class TypingDots extends StatefulWidget {
  final Color color;
  final double dotSize;

  const TypingDots({
    super.key,
    this.color = AppColors.primaryPink,
    this.dotSize = 9,
  });

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (index) {
            // Each dot is a little behind the one before it.
            final phase = (_controller.value - index * 0.15) % 1.0;
            final wave = phase < 0.5 ? math.sin(phase * 2 * math.pi) : 0.0;
            return Container(
              margin: EdgeInsets.symmetric(horizontal: widget.dotSize * 0.3),
              child: Transform.translate(
                offset: Offset(0, -wave * widget.dotSize * 0.8),
                child: Opacity(
                  opacity: 0.45 + wave * 0.55,
                  child: Container(
                    width: widget.dotSize,
                    height: widget.dotSize,
                    decoration: BoxDecoration(
                      color: widget.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}

// Full-screen loading: dots in the center with a short message.
class LoadingView extends StatelessWidget {
  final String message;
  final bool dark;

  const LoadingView({super.key, required this.message, this.dark = false});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TypingDots(color: dark ? AppColors.white : AppColors.primaryPink),
          const SizedBox(height: 16),
          Text(
            message,
            style: const TextStyle(color: AppColors.softGrey, fontSize: 14),
          ),
        ],
      ),
    );
  }
}

// A pink rounded button that shows the typing dots while [loading].
class PinkButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool loading;
  final double height;
  final double? width;

  const PinkButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.loading = false,
    this.height = 56,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: width,
      child: ElevatedButton(
        onPressed: loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryPink,
          disabledBackgroundColor: AppColors.primaryPink,
          foregroundColor: AppColors.white,
          elevation: 4,
          shadowColor: AppColors.primaryPink,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(height / 2),
          ),
        ),
        child: loading
            ? const TypingDots(color: AppColors.white)
            : Text(
                text,
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }
}

// Friendly error message with a Retry button (dots while retrying).
class ErrorRetryView extends StatelessWidget {
  final String message;
  final bool retrying;
  final VoidCallback onRetry;

  const ErrorRetryView({
    super.key,
    required this.message,
    required this.retrying,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 36,
              backgroundColor: AppColors.softPink,
              child: Icon(Icons.wifi_off_rounded,
                  color: AppColors.primaryPink, size: 34),
            ),
            const SizedBox(height: 20),
            const Text(
              'Something went wrong',
              style: TextStyle(
                color: AppColors.deepPink,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.softGrey, fontSize: 14, height: 1.4),
            ),
            const SizedBox(height: 24),
            PinkButton(
              text: 'Retry',
              loading: retrying,
              onPressed: onRetry,
              height: 48,
              width: 160,
            ),
          ],
        ),
      ),
    );
  }
}

// Icon in a soft pink circle + title + description, for empty states.
class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: const BoxDecoration(
                color: AppColors.softPink,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: const BoxDecoration(
                    color: AppColors.white,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: AppColors.primaryPink, size: 40),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.deepPink,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: AppColors.softGrey, fontSize: 15, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

// Round profile picture. Falls back to the first letter of the name.
class UserAvatar extends StatelessWidget {
  final String? url;
  final String name;
  final double radius;

  const UserAvatar({
    super.key,
    required this.url,
    required this.name,
    this.radius = 24,
  });

  @override
  Widget build(BuildContext context) {
    final letter = name.isEmpty ? '?' : name[0].toUpperCase();
    final fallback = CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.softPink,
      child: Text(
        letter,
        style: TextStyle(
          color: AppColors.deepPink,
          fontWeight: FontWeight.bold,
          fontSize: radius * 0.8,
        ),
      ),
    );

    if (url == null || url!.isEmpty) return fallback;

    return ClipOval(
      child: Image.network(
        url!,
        width: radius * 2,
        height: radius * 2,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback,
      ),
    );
  }
}


// Opens a profile picture on the whole screen (like Facebook): black
// background, pinch to zoom, swipe down or tap to close.
void openFullScreenPhoto(BuildContext context, String? url) {
  if (url == null || url.isEmpty) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
          const SnackBar(content: Text('No profile picture to show yet.')));
    return;
  }
  Navigator.of(context, rootNavigator: true).push(PageRouteBuilder(
    opaque: true,
    barrierColor: Colors.black,
    pageBuilder: (_, __, ___) => FullScreenPhoto(url: url),
    transitionsBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
  ));
}

class FullScreenPhoto extends StatelessWidget {
  final String url;

  const FullScreenPhoto({super.key, required this.url});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: Dismissible(
              key: const Key('full_screen_photo'),
              direction: DismissDirection.down,
              onDismissed: (_) => Navigator.of(context).pop(),
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: InteractiveViewer(
                  minScale: 1,
                  maxScale: 4,
                  // The picture is stretched to the full screen size first,
                  // so a small picture is never shown tiny.
                  child: SizedBox.expand(
                    child: Image.network(
                      url,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      loadingBuilder: (context, child, progress) =>
                          progress == null
                              ? child
                              : const Center(
                                  child: CircularProgressIndicator(
                                      color: Colors.white),
                                ),
                      errorBuilder: (context, error, stackTrace) =>
                          const Center(
                        child: Icon(Icons.broken_image_rounded,
                            color: Colors.white, size: 64),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white, size: 30),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =========================================================================
// Live-stream widgets (shared by the Viewer and Host live screens)
// =========================================================================

// 999 -> 999, 1000 -> 1K, 10000 -> 10K, 1200000 -> 1.2M
String formatCompactCount(int n) {
  String shorten(double value, String suffix) {
    // Cut (not round) to one decimal so 1999 shows 1.9K, never 2K.
    final cut = (value * 10).floor() / 10;
    final text = cut == cut.roundToDouble()
        ? cut.toInt().toString()
        : cut.toStringAsFixed(1);
    return '$text$suffix';
  }

  if (n >= 1000000) return shorten(n / 1000000, 'M');
  if (n >= 1000) return shorten(n / 1000, 'K');
  return n.toString();
}

// A flower arrived ("flower:new"): the recipient's tile shows their new total
// of diamonds for this live (recipient_diamonds, sent by the server).
List<ParticipantModel> applyFlowerDiamonds(
    List<ParticipantModel> stage, Map<String, dynamic> flower) {
  final total = flower['recipient_diamonds'];
  final recipient = flower['recipient'];
  if (total is! num || recipient is! Map || recipient['id'] is! int) {
    return stage;
  }
  final recipientId = recipient['id'] as int;
  // A gift to a guest also gives the host a share: the host's total changes too.
  final hostId = flower['host_id'];
  final hostTotal = flower['host_diamonds'];
  return [
    for (final p in stage)
      if (p.id == recipientId)
        p.copyWith(diamonds: total.toInt())
      else if (hostId is int && hostTotal is num && p.id == hostId)
        p.copyWith(diamonds: hostTotal.toInt())
      else
        p,
  ];
}

// Finds the real VideoSDK participant for a person on stage.
// Both live screens join the video room with the user's id as the display
// name, so the stage list from the backend can be matched to the video feeds.
Participant? findVideoParticipant(int userId, int? myUserId) {
  if (userId == myUserId) return VideoSdkService.localParticipant;
  for (final p in VideoSdkService.remoteParticipants) {
    if (p.displayName == userId.toString()) return p;
  }
  return null;
}

// Small circular dark button with an icon and a label (right-side actions).
class LiveActionButton extends StatelessWidget {
  final Widget icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;

  const LiveActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: busy ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.45),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: busy ? const TypingDots(color: AppColors.white, dotSize: 5) : icon,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// 999 -> 999, 1000 -> 1.0K, 1234 -> 1.23K, 12345 -> 12.3K, 123456 -> 123K,
// 1200000 -> 1.20M. The same style TikTok shows on each guest's tile:
// three digits that matter, cut (never rounded up) so 1999 is 1.99K.
String formatDiamondCount(int n) {
  if (n < 0) n = 0;
  String shorten(int value, int unit, String suffix) {
    final whole = value ~/ unit;
    if (whole >= 100) return '$whole$suffix';
    final decimals = whole >= 10 ? 1 : 2;
    final scale = decimals == 1 ? 10 : 100;
    final cut = ((value * scale) ~/ unit); // value / unit, cut to `decimals`
    var text = (cut / scale).toStringAsFixed(decimals);
    // 1.20K shows as 1.2K and 1.00K as 1.0K (always at least one decimal).
    if (decimals == 2 && text.endsWith('0')) {
      text = text.substring(0, text.length - 1);
    }
    return '$text$suffix';
  }

  if (n >= 1000000) return shorten(n, 1000000, 'M');
  if (n >= 1000) return shorten(n, 1000, 'K');
  return n.toString();
}

// The people on stage as real video, laid out like TikTok live:
//  - 1 person fills the area;
//  - 2 people sit side by side;
//  - 3 to 6 people are tall tiles in a grid (3 across, 2 rows for 6);
//  - 7 to 9 people: the host is one big tile on the left and the guests are
//    small tiles in two columns on the right.
// Every guest tile shows the diamonds that guest received in this live, the
// host tile shows a "Host" badge. Tapping a tile calls onTapTile.
class LiveStageGrid extends StatelessWidget {
  final List<ParticipantModel> stage;
  final int? myUserId;
  final int? selectedId; // the flower recipient (pink outline)
  final void Function(ParticipantModel person) onTapTile;
  // Everyone the host muted (a small crossed-out microphone is shown).
  final Set<int> mutedIds;
  // Viewer screen: shows the small "+" (follow) on guest tiles. Tapping it
  // calls onFollow; people in followedIds no longer show it.
  final void Function(ParticipantModel person)? onFollow;
  final Set<int> followedIds;
  // Keeps the tiles clear of the header at the top and of the comments and
  // buttons at the bottom (not used when only one person is on stage).
  final double topInset;
  final double bottomInset;

  const LiveStageGrid({
    super.key,
    required this.stage,
    required this.myUserId,
    required this.selectedId,
    required this.onTapTile,
    this.mutedIds = const {},
    this.onFollow,
    this.followedIds = const {},
    this.topInset = 0,
    this.bottomInset = 0,
  });

  static const double _gap = 3;
  // A TikTok tile in the grid is a little taller than it is wide.
  static const double _gridAspect = 0.69; // width / height
  // The small tiles beside the big host tile are almost square.
  static const double _smallAspect = 1.03;

  @override
  Widget build(BuildContext context) {
    // The host first, then the guests in the order the server gave.
    final people = <ParticipantModel>[
      ...stage.where((p) => p.role == 'host'),
      ...stage.where((p) => p.role != 'host'),
    ].take(9).toList();
    if (people.isEmpty) return const SizedBox.shrink();

    // Alone on stage: the tile fills the screen, so its badges start under the header.
    if (people.length == 1) return _tile(people[0], topOffset: topInset);

    return Padding(
      padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
      child: LayoutBuilder(builder: (context, c) {
        if (people.length == 2) return _twoPeople(people, c);
        if (people.length <= 6) return _evenGrid(people, c);
        return _hostBig(people, c);
      }),
    );
  }

  // Two portrait 9:16 tiles side by side, centred in the area.
  Widget _twoPeople(List<ParticipantModel> people, BoxConstraints c) {
    double w = (c.maxWidth - _gap) / 2;
    double h = w * 16 / 9;
    if (h > c.maxHeight) {
      h = c.maxHeight;
      w = h * 9 / 16;
    }
    return Center(
      child: SizedBox(
        width: w * 2 + _gap,
        height: h,
        child: Row(
          children: [
            SizedBox(width: w, height: h, child: _tile(people[0])),
            const SizedBox(width: _gap),
            SizedBox(width: w, height: h, child: _tile(people[1])),
          ],
        ),
      ),
    );
  }

  // 3 people: one row of three. 4: 2 x 2. 5 and 6: three across, two rows
  // (a short last row is centred).
  Widget _evenGrid(List<ParticipantModel> people, BoxConstraints c) {
    final columns = people.length == 4 ? 2 : 3;
    final rowCount = (people.length / columns).ceil();
    double w = (c.maxWidth - _gap * (columns - 1)) / columns;
    double h = w / _gridAspect;
    final totalHeight = h * rowCount + _gap * (rowCount - 1);
    if (totalHeight > c.maxHeight && c.maxHeight > 0) {
      final scale = (c.maxHeight - _gap * (rowCount - 1)) / (h * rowCount);
      w *= scale;
      h *= scale;
    }
    final rows = <Widget>[];
    for (int start = 0; start < people.length; start += columns) {
      final cells = <Widget>[];
      for (int i = start; i < start + columns && i < people.length; i++) {
        if (cells.isNotEmpty) cells.add(const SizedBox(width: _gap));
        cells.add(SizedBox(width: w, height: h, child: _tile(people[i])));
      }
      if (rows.isNotEmpty) rows.add(const SizedBox(height: _gap));
      rows.add(Row(mainAxisAlignment: MainAxisAlignment.center, children: cells));
    }
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: rows),
    );
  }

  // 7 to 9 people: the host is a big tile (two columns wide) on the left,
  // the guests are small tiles in two columns on the right.
  Widget _hostBig(List<ParticipantModel> people, BoxConstraints c) {
    final guests = people.sublist(1);
    final rowCount = (guests.length / 2).ceil();
    double colW = (c.maxWidth - _gap * 3) / 4;
    double smallH = colW / _smallAspect;
    final totalHeight = smallH * rowCount + _gap * (rowCount - 1);
    if (totalHeight > c.maxHeight && c.maxHeight > 0) {
      final scale = (c.maxHeight - _gap * (rowCount - 1)) / (smallH * rowCount);
      colW *= scale;
      smallH *= scale;
    }
    final bigW = colW * 2 + _gap;
    final bigH = smallH * rowCount + _gap * (rowCount - 1);

    final rightRows = <Widget>[];
    for (int start = 0; start < guests.length; start += 2) {
      final cells = <Widget>[
        SizedBox(width: colW, height: smallH, child: _tile(guests[start])),
        const SizedBox(width: _gap),
        start + 1 < guests.length
            ? SizedBox(width: colW, height: smallH, child: _tile(guests[start + 1]))
            : SizedBox(width: colW, height: smallH),
      ];
      if (rightRows.isNotEmpty) rightRows.add(const SizedBox(height: _gap));
      rightRows.add(Row(children: cells));
    }

    return Center(
      child: SizedBox(
        width: bigW + _gap + colW * 2 + _gap,
        height: bigH,
        child: Row(
          children: [
            SizedBox(width: bigW, height: bigH, child: _tile(people[0])),
            const SizedBox(width: _gap),
            Column(children: rightRows),
          ],
        ),
      ),
    );
  }

  Widget _tile(ParticipantModel person, {double topOffset = 0}) {
    final isMe = person.id == myUserId;
    final isHost = person.role == 'host';
    return _LiveTile(
      key: ValueKey('tile-${person.id}'),
      person: person,
      myUserId: myUserId,
      isMe: isMe,
      selected: person.id == selectedId,
      onTap: () => onTapTile(person),
      topOffset: topOffset,
      muted: !isHost && (person.muted || mutedIds.contains(person.id)),
      onFollow: (onFollow != null &&
              !isHost &&
              !isMe &&
              !followedIds.contains(person.id))
          ? () => onFollow!(person)
          : null,
    );
  }
}

// Finds the camera feed of a person on stage and redraws when it appears or
// changes. It checks a few times a second because the VideoSDK stream can
// arrive after the tile was first drawn (which left "Camera off" showing).
class _LiveTile extends StatefulWidget {
  final ParticipantModel person;
  final int? myUserId;
  final bool isMe;
  final bool selected;
  final VoidCallback onTap;
  final bool muted;
  final VoidCallback? onFollow; // the small "+" on the name label
  final double topOffset; // keeps the badges clear of the header

  const _LiveTile({
    super.key,
    required this.person,
    required this.myUserId,
    required this.isMe,
    required this.selected,
    required this.onTap,
    this.muted = false,
    this.onFollow,
    this.topOffset = 0,
  });

  @override
  State<_LiveTile> createState() => _LiveTileState();
}

class _LiveTileState extends State<_LiveTile> {
  Timer? _timer;
  RTCVideoRenderer? _renderer;
  bool _ready = false; // the renderer is really delivering frames
  String _info = 'no renderer';
  String _lastLogged = '';

  @override
  void initState() {
    super.initState();
    _scan(redraw: false);
    _timer = Timer.periodic(
        const Duration(milliseconds: 500), (_) => _scan(redraw: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // (frames are arriving, short description) for one renderer.
  // A closed renderer has no texture and no source, even though it can still
  // remember an old frame size, so those are checked too.
  (bool, String) _probe(RTCVideoRenderer? r) {
    if (r == null) return (false, 'null');
    try {
      final d = r as dynamic;
      final tex = d.textureId;
      final src = d.srcObject != null;
      final w = d.value.width;
      final h = d.value.height;
      // In this VideoSDK build the picture is drawn by a native view, so
      // textureId/srcObject stay null even when it works. A real frame size
      // is the reliable sign that frames are arriving.
      final ready = w is num && w > 0 && h is num && h > 0;
      return (ready, 'tex=$tex src=$src size=${w}x$h');
    } catch (e) {
      // Cannot inspect it: assume it works and let it draw.
      return (true, 'unreadable ($e)');
    }
  }

  // Looks at EVERY video stream of this person and keeps the one that is
  // really alive (a person can briefly have an old, closed stream too).
  void _scan({required bool redraw}) {
    final p = findVideoParticipant(widget.person.id, widget.myUserId);
    RTCVideoRenderer? best; // a live one, or else the first one found
    bool bestReady = false;
    final parts = <String>[];
    if (p != null) {
      for (final st in p.streams.values) {
        final kind = st.kind.toString().toLowerCase();
        if (!kind.contains('video')) {
          parts.add(kind);
          continue;
        }
        final r = st.renderer;
        final probe = _probe(r);
        parts.add('video(${probe.$2})');
        if (r == null) continue;
        if (probe.$1 && !bestReady) {
          best = r;
          bestReady = true;
        } else if (best == null) {
          best = r;
        }
      }
    }
    final info =
        p == null ? 'participant NOT FOUND' : (parts.isEmpty ? 'no streams' : parts.join(' | '));

    if (info != _lastLogged) {
      _lastLogged = info;
      Diagnostics.log('TILE', 'user=${widget.person.id} me=${widget.isMe} $info');
    }

    final changed = !identical(best, _renderer) ||
        bestReady != _ready ||
        (kDebugMode && info != _info);
    if (!changed) return;
    _renderer = best;
    _ready = bestReady;
    _info = info;
    if (redraw && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return _LiveTileView(
      person: widget.person,
      renderer: _renderer,
      ready: _ready,
      info: _info,
      isMe: widget.isMe,
      selected: widget.selected,
      onTap: widget.onTap,
      muted: widget.muted,
      onFollow: widget.onFollow,
      topOffset: widget.topOffset,
    );
  }
}

class _LiveTileView extends StatelessWidget {
  final ParticipantModel person;
  final RTCVideoRenderer? renderer;
  final bool ready; // frames are arriving
  final String info; // debug text
  final bool isMe;
  final bool selected;
  final VoidCallback onTap;
  final bool muted;
  final VoidCallback? onFollow;
  final double topOffset;

  const _LiveTileView({
    required this.person,
    required this.renderer,
    required this.ready,
    required this.info,
    required this.isMe,
    required this.selected,
    required this.onTap,
    this.muted = false,
    this.onFollow,
    this.topOffset = 0,
  });

  @override
  Widget build(BuildContext context) {
    final name = person.username;
    final renderer = this.renderer;
    final isHost = person.role == 'host';

    return LayoutBuilder(builder: (context, constraints) {
      // Small tiles (next to the big host tile) use smaller text and icons.
      final compact = constraints.maxWidth < 120;
      final pad = compact ? 4.0 : 6.0;
      final radius = compact ? 8.0 : 10.0;
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Container(
              color: AppColors.darkSurface,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (renderer != null)
                    RTCVideoView(
                      renderer,
                      key: ValueKey(renderer.hashCode),
                      // Only the front camera is mirrored (like a selfie).
                      mirror: isMe && VideoSdkService.isFrontCamera,
                      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    ),
                  // No camera yet, or the camera is connected but no picture
                  // has arrived: show the avatar instead of a black box.
                  if (!ready)
                    Container(
                      color: AppColors.darkSurface,
                      child: Center(
                        child: UserAvatar(
                            url: person.avatarUrl,
                            name: name,
                            radius: compact ? 18 : 30),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // The tap layer sits ABOVE the video. The video is drawn by a native
          // view that can swallow touches, so a tap handler underneath it (or
          // on a parent) was unreliable. This layer always receives the tap.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: const SizedBox.expand(),
            ),
          ),
          // Top left: the diamonds this person received in this live. The host
          // also has the "Host" badge next to them.
          Positioned(
            top: pad + topOffset,
            left: pad,
            child: IgnorePointer(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isHost) ...[
                    _HostBadge(compact: compact),
                    SizedBox(width: compact ? 3 : 5),
                  ],
                  _DiamondChip(count: person.diamonds, compact: compact),
                ],
              ),
            ),
          ),
          // Top right: who the flowers go to.
          if (selected)
            Positioned(
              top: pad + topOffset,
              right: pad,
              child: IgnorePointer(
                child: Container(
                  padding: EdgeInsets.all(compact ? 3 : 4),
                  decoration: const BoxDecoration(
                    color: AppColors.primaryPink,
                    shape: BoxShape.circle,
                  ),
                  child: Image.asset('asset/flower.png',
                      width: compact ? 11 : 15, height: compact ? 11 : 15),
                ),
              ),
            ),
          // Bottom: name label (with the "+" follow button) and the muted mic.
          Positioned(
            left: pad,
            right: pad,
            bottom: pad,
            child: Row(
              children: [
                Flexible(
                  child: Container(
                    padding: EdgeInsets.only(
                        left: compact ? 6 : 8,
                        right: (onFollow != null && !compact) ? 3 : (compact ? 6 : 8),
                        top: 2,
                        bottom: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                color: AppColors.white,
                                fontSize: compact ? 9 : 11,
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (onFollow != null && !compact) ...[
                          const SizedBox(width: 4),
                          GestureDetector(
                            onTap: onFollow,
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.25),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.add_rounded,
                                  color: AppColors.white, size: 14),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (muted) ...[
                  const SizedBox(width: 4),
                  IgnorePointer(
                    child: Icon(Icons.mic_off_rounded,
                        color: AppColors.white,
                        size: compact ? 13 : 17,
                        shadows: const [
                          Shadow(color: Colors.black54, blurRadius: 4)
                        ]),
                  ),
                ],
              ],
            ),
          ),
          // Rounded pink outline on the selected flower recipient.
          if (selected)
            IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  border: Border.all(color: AppColors.primaryPink, width: 2.5),
                ),
              ),
            ),
        ],
      );
    });
  }
}

// "Host" badge on the host's tile (like TikTok's golden label).
class _HostBadge extends StatelessWidget {
  final bool compact;
  const _HostBadge({required this.compact});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 5 : 7, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFE8A33D).withOpacity(0.92),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.person_rounded,
              color: const Color(0xFF5B3A00), size: compact ? 10 : 12),
          const SizedBox(width: 2),
          Text(
            'Host',
            style: TextStyle(
                color: const Color(0xFF5B3A00),
                fontSize: compact ? 9 : 11,
                fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

// Round blue diamond icon + the diamonds the guest received (1.2K style).
class _DiamondChip extends StatelessWidget {
  final int count;
  final bool compact;
  const _DiamondChip({required this.count, required this.compact});

  @override
  Widget build(BuildContext context) {
    final size = compact ? 11.0 : 15.0;
    return Container(
      padding: EdgeInsets.fromLTRB(compact ? 3 : 4, 2, compact ? 6 : 8, 2),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.38),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF7FD6FF), Color(0xFF2E8BFF)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Icon(Icons.diamond_rounded,
                color: Colors.white, size: size - 5),
          ),
          SizedBox(width: compact ? 3 : 4),
          // The number counts up to the new total (like counting coins).
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: count.toDouble()),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => Text(
              formatDiamondCount(value.round()),
              style: TextStyle(
                  color: AppColors.white,
                  fontSize: compact ? 10 : 12,
                  fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

// Transparent scrolling comments. The newest comment is at the bottom.
class LiveCommentList extends StatelessWidget {
  final List<CommentModel> comments;
  // Called when a commenter's row is tapped (opens their profile card).
  final void Function(UserModel user)? onTapUser;

  const LiveCommentList({super.key, required this.comments, this.onTapUser});

  @override
  Widget build(BuildContext context) {
    if (comments.isEmpty) return const SizedBox.shrink();

    return ShaderMask(
      // Older comments fade out at the top.
      shaderCallback: (rect) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Colors.white],
        stops: [0.0, 0.25],
      ).createShader(rect),
      blendMode: BlendMode.dstIn,
      child: ListView.builder(
        reverse: true,
        padding: EdgeInsets.zero,
        itemCount: comments.length,
        itemBuilder: (context, index) {
          final comment = comments[comments.length - 1 - index];
          final name = comment.user.username;
          return Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTapUser == null ? null : () => onTapUser!(comment.user),
              child: Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.35),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UserAvatar(
                      url: comment.user.avatarUrl, name: name, radius: 13),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.softPink,
                              fontSize: 12,
                              fontWeight: FontWeight.bold),
                        ),
                        Text(
                          comment.text,
                          style: const TextStyle(
                              color: AppColors.white, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ),
          );
        },
      ),
    );
  }
}

// Comment text field + flower button + send button.
class LiveInputBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback onFlower;
  // Host only: shows an invite button beside the flower button. It opens the
  // viewers list where each viewer can be invited to the stage.
  final VoidCallback? onInvite;

  const LiveInputBar({
    super.key,
    required this.controller,
    required this.onSend,
    required this.onFlower,
    this.onInvite,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            maxLength: 200,
            maxLines: 1,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => onSend(),
            style: const TextStyle(color: AppColors.white, fontSize: 14),
            buildCounter: (context,
                    {required currentLength,
                    required isFocused,
                    required maxLength}) =>
                null,
            decoration: InputDecoration(
              hintText: 'Say something...',
              hintStyle:
                  const TextStyle(color: AppColors.softGrey, fontSize: 14),
              filled: true,
              fillColor: AppColors.darkSurface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(26),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        if (onInvite != null) ...[
          const SizedBox(width: 10),
          GestureDetector(
            onTap: onInvite,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.darkSurface,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primaryPink, width: 1.5),
              ),
              child: const Icon(Icons.group_add_rounded,
                  color: AppColors.primaryPink, size: 22),
            ),
          ),
        ],
        const SizedBox(width: 10),
        GestureDetector(
          onTap: onFlower,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.darkSurface,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.primaryPink, width: 1.5),
            ),
            child: Padding(
              padding: const EdgeInsets.all(9),
              child: Image.asset('asset/flower.png'),
            ),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: onSend,
          child: Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: AppColors.primaryPink,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.send_rounded,
                color: AppColors.white, size: 21),
          ),
        ),
      ],
    );
  }
}

// ---------- Flower animation ----------

// One flower gift received through the "flower:new" socket event.
class FlowerEvent {
  final int id;
  final String senderName;
  final String? senderAvatar;
  final String recipientName;
  final int quantity;
  final String itemCode; // which gift picture to float up
  final String itemName;
  final double align; // -1 (left) .. 1 (right)

  FlowerEvent({
    required this.id,
    required this.senderName,
    required this.senderAvatar,
    required this.recipientName,
    required this.quantity,
    this.itemCode = 'flower',
    this.itemName = 'Flower',
    required this.align,
  });

  // [data] is the payload of LiveStreamService.onFlower():
  // gift_id, stream_id, quantity, item {code, name}, sender, recipient, ...
  factory FlowerEvent.fromSocket(Map<String, dynamic> data, int counter) {
    String nameOf(dynamic user) {
      if (user is Map) {
        final username = user['username'];
        if (username is String && username.isNotEmpty) return username;
      }
      return 'Someone';
    }

    final sender = data['sender'];
    final quantity = data['quantity'];
    final item = data['item'];
    return FlowerEvent(
      itemCode: item is Map && item['code'] is String
          ? item['code'] as String
          : 'flower',
      itemName: item is Map && item['name'] is String
          ? item['name'] as String
          : 'Flower',
      id: counter,
      senderName: nameOf(sender),
      senderAvatar: sender is Map ? sender['avatar_url'] as String? : null,
      recipientName: nameOf(data['recipient']),
      quantity: quantity is int ? quantity : 1,
      align: (math.Random().nextDouble() * 1.0) - 0.5,
    );
  }
}

// Floats a flower card upward, then calls [onDone].
class FlowerFloat extends StatefulWidget {
  final FlowerEvent event;
  final VoidCallback onDone;

  const FlowerFloat({super.key, required this.event, required this.onDone});

  @override
  State<FlowerFloat> createState() => _FlowerFloatState();
}

class _FlowerFloatState extends State<FlowerFloat>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  )..forward();

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onDone();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.event;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        final rise = Curves.easeOut.transform(t);
        final opacity = t < 0.75 ? 1.0 : (1 - t) / 0.25;
        return Align(
          alignment: Alignment(e.align, 0.75 - 1.5 * rise),
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: 0.85 + 0.15 * math.min(1.0, t * 5),
              child: child,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
        decoration: BoxDecoration(
          color: AppColors.darkSurface.withOpacity(0.9),
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: AppColors.primaryPink, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.primaryPink.withOpacity(0.4),
              blurRadius: 16,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            UserAvatar(url: e.senderAvatar, name: e.senderName, radius: 18),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    e.senderName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold),
                  ),
                  Text(
                    'to ${e.recipientName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.softPink, fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Image.asset(giftAssetFor(e.itemCode), width: 38, height: 38),
            const SizedBox(width: 4),
            Text(
              '×${e.quantity}',
              style: const TextStyle(
                color: AppColors.gold,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Gift bottom sheet ----------

// Opens the gift sheet: the flower and the other gifts, with 1x / 2x / 5x.
// Tapping a gift sends it at once (no loading screen, like a comment) and the
// sheet stays open so several gifts can follow each other. The animation
// itself arrives through the socket (onFlower).
//
// [block] is set when the gift would go to the person's own self (the host
// has nobody on the stage yet, or has not chosen a guest). The sheet still
// opens so the host can look at the gifts, and tapping one explains why it
// cannot be sent in a dialog.
Future<bool?> showFlowerGiftSheet(
  BuildContext context, {
  required int streamId,
  required ParticipantModel recipient,
  GiftBlock? block,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) =>
        _GiftSheet(streamId: streamId, recipient: recipient, block: block),
  );
}

// The words and the optional action of the "cannot send this gift" dialog.
class GiftBlock {
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback? onAction; // runs after the dialog and the sheet closed

  const GiftBlock({
    required this.title,
    required this.message,
    required this.actionLabel,
    this.onAction,
  });
}

// Pop-up that grows in with a soft bounce. Returns true when the main
// button was pressed, false/null when it was closed.
Future<bool?> showGiftBlockedDialog(BuildContext context, GiftBlock block) {
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (dialogContext, _, __) {
      return Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 28),
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 16),
            constraints: const BoxConstraints(maxWidth: 360),
            decoration: BoxDecoration(
              color: AppColors.darkSurface,
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('asset/flower.png', width: 72, height: 72),
                const SizedBox(height: 16),
                Text(block.title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(block.message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: AppColors.softGrey, fontSize: 14, height: 1.4)),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPink,
                      foregroundColor: AppColors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24)),
                    ),
                    child: Text(block.actionLabel,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold)),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Close',
                      style: TextStyle(color: AppColors.softGrey)),
                ),
              ],
            ),
          ),
        ),
      );
    },
    transitionBuilder: (_, animation, __, child) {
      final curved =
          CurvedAnimation(parent: animation, curve: Curves.easeOutBack);
      return FadeTransition(
        opacity: animation,
        child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(curved), child: child),
      );
    },
  );
}

class _GiftSheet extends StatefulWidget {
  final int streamId;
  final ParticipantModel recipient;
  final GiftBlock? block;

  const _GiftSheet(
      {required this.streamId, required this.recipient, this.block});

  @override
  State<_GiftSheet> createState() => _GiftSheetState();
}

class _GiftSheetState extends State<_GiftSheet> {
  static const List<int> _multipliers = [1, 2, 5];

  List<GiftItemModel> _items = GiftService.cachedItems ??
      const [GiftItemModel.flower]; // the list is refreshed below
  WalletModel? _wallet;
  bool _loadingWallet = true;
  int _serverFlowers = 0; // the balance the server last told us
  int _pendingCost = 0; // gifts on their way (taken off the shown balance)
  int _multiplier = 1;
  String? _message;
  String? _lastSentCode; // the tile that just "pulsed"
  int _sentFlash = 0; // "xN" shown on that tile
  Timer? _flashTimer;

  int get _flowersShown => _serverFlowers - _pendingCost;

  @override
  void initState() {
    super.initState();
    _loadWallet();
    _loadItems();
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadItems() async {
    try {
      final items = await GiftService.getGiftItems();
      if (!mounted) return;
      setState(() => _items = items);
    } catch (_) {
      // Keep what is shown (the cached list or the plain flower).
    }
  }

  Future<void> _loadWallet() async {
    setState(() => _loadingWallet = true);
    try {
      final wallet = await WalletService.getWallet();
      if (!mounted) return;
      setState(() {
        _wallet = wallet;
        _serverFlowers = wallet.flowers;
        _loadingWallet = false;
        _message = null;
      });
    } on ApiException catch (e) {
      _walletFailed(e.message);
    } catch (_) {
      _walletFailed('Could not load your balance.');
    }
  }

  void _walletFailed(String message) {
    if (!mounted) return;
    setState(() {
      _loadingWallet = false;
      _message = message;
    });
  }

  // One tap = one gift sent. The balance changes on screen straight away and
  // the request runs in the background (the server answer only corrects it).
  void _tapGift(GiftItemModel item) {
    final block = widget.block;
    if (block != null) {
      _explainBlock(block);
      return;
    }
    if (_wallet == null) return; // the balance has not loaded yet
    final cost = item.flowerCost * _multiplier;
    if (_flowersShown < cost) {
      setState(() => _message = 'You do not have enough flowers for this gift.');
      return;
    }
    final quantity = _multiplier;
    setState(() {
      _pendingCost += cost;
      _message = null;
      _sentFlash = _lastSentCode == item.code ? _sentFlash + quantity : quantity;
      _lastSentCode = item.code;
    });
    _flashTimer?.cancel();
    _flashTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _lastSentCode = null);
    });
    _sendInBackground(item, quantity, cost);
  }

  Future<void> _explainBlock(GiftBlock block) async {
    final pressed = await showGiftBlockedDialog(context, block);
    if (pressed != true || !mounted) return;
    Navigator.pop(context); // close the gift list
    block.onAction?.call();
  }

  Future<void> _sendInBackground(
      GiftItemModel item, int quantity, int cost) async {
    // One id per tap. A network error retries with the SAME id, so the gift
    // is never charged twice.
    final requestId = const Uuid().v4();
    ApiException? failure;
    int? flowersLeft;
    for (int attempt = 0; attempt < 3; attempt++) {
      try {
        final result = await GiftService.sendFlowerGift(
          streamId: widget.streamId,
          recipientId: widget.recipient.id,
          quantity: quantity,
          requestId: requestId,
          itemCode: item.code,
        );
        flowersLeft = result.flowersLeft;
        failure = null;
        break;
      } on ApiException catch (e) {
        failure = e;
        if (e.statusCode != 0) break; // the server answered: do not retry
        await Future<void>.delayed(const Duration(seconds: 1));
      } catch (_) {
        failure = ApiException('Could not send the gift. Please try again.',
            statusCode: 400);
        break;
      }
    }
    if (!mounted) return;
    final error = failure;
    final left = flowersLeft;
    setState(() {
      _pendingCost -= cost;
      if (left != null) {
        // Several gifts can be in flight: the lowest answer is the latest.
        _serverFlowers = left < _serverFlowers ? left : _serverFlowers;
      } else if (error != null) {
        _message = error.message;
      }
    });
    if (error?.errorCode == 'insufficient_flowers' ||
        error?.errorCode == 'item_unavailable') {
      _loadWallet();
      _loadItems();
    }
  }

  Future<void> _openBuyFlowers() async {
    await Navigator.pushNamed(context, '/buy-flowers');
    if (!mounted) return;
    _loadWallet();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.recipient;
    final name = widget.block == null ? r.username : '${r.username} (you)';
    final wallet = _wallet;
    final cheapest = _items.fold<int>(
        1 << 30, (m, i) => i.flowerCost < m ? i.flowerCost : m);
    final lowOnFlowers = wallet != null && _flowersShown < cheapest * _multiplier;

    return Container(
        padding: EdgeInsets.fromLTRB(
            16, 12, 16, 16 + MediaQuery.of(context).viewPadding.bottom),
        decoration: const BoxDecoration(
          color: AppColors.darkSurface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.softGrey.withOpacity(0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                UserAvatar(url: r.avatarUrl, name: name, radius: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.block == null ? 'Send a gift to' : 'Gifts',
                          style: const TextStyle(
                              color: AppColors.softGrey, fontSize: 12)),
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                if (_loadingWallet)
                  const TypingDots(color: AppColors.primaryPink)
                else if (wallet != null)
                  _balanceChip(Icons.local_florist_rounded,
                      AppColors.primaryPink, '$_flowersShown'),
              ],
            ),
            const SizedBox(height: 14),
            _buildItems(),
            const SizedBox(height: 12),
            Row(
              children: [
                const Text('Amount',
                    style: TextStyle(color: AppColors.softGrey, fontSize: 13)),
                const SizedBox(width: 12),
                for (final m in _multipliers) ...[
                  _multiplierChip(m),
                  const SizedBox(width: 8),
                ],
              ],
            ),
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(_message!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: AppColors.primaryPink, fontSize: 13)),
            ],
            if (lowOnFlowers)
              TextButton(
                onPressed: _openBuyFlowers,
                child: const Text('Get Flowers',
                    style: TextStyle(
                        color: AppColors.primaryPink,
                        fontWeight: FontWeight.bold)),
              )
            else
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Tap a gift to send it right away.',
                    style: TextStyle(color: AppColors.softGrey, fontSize: 12)),
              ),
          ],
        ),
    );
  }

  // The gifts, four to a row.
  Widget _buildItems() {
    return LayoutBuilder(builder: (context, constraints) {
      const gap = 8.0;
      final tileWidth = (constraints.maxWidth - gap * 3) / 4;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final item in _items)
            SizedBox(width: tileWidth, child: _giftTile(item)),
        ],
      );
    });
  }

  Widget _giftTile(GiftItemModel item) {
    final flashing = _lastSentCode == item.code;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _tapGift(item),
      child: AnimatedScale(
        scale: flashing ? 1.08 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: Container(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
          decoration: BoxDecoration(
            color: AppColors.darkBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: flashing
                  ? AppColors.primaryPink
                  : AppColors.softGrey.withOpacity(0.25),
              width: flashing ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 52,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Image.asset(giftAssetFor(item.code),
                        width: 52, height: 52, fit: BoxFit.contain),
                    if (flashing)
                      Positioned(
                        top: -4,
                        right: -2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColors.primaryPink,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text('×$_sentFlash',
                              style: const TextStyle(
                                  color: AppColors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900)),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.local_florist_rounded,
                      color: AppColors.primaryPink, size: 12),
                  const SizedBox(width: 2),
                  Text('${item.flowerCost}',
                      style: const TextStyle(
                          color: AppColors.gold,
                          fontSize: 12,
                          fontWeight: FontWeight.bold)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _multiplierChip(int amount) {
    final active = amount == _multiplier;
    return GestureDetector(
      onTap: () => setState(() {
        _multiplier = amount;
        _message = null;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.primaryPink : AppColors.darkBackground,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: active
                  ? AppColors.primaryPink
                  : AppColors.softGrey.withOpacity(0.4)),
        ),
        child: Text('${amount}x',
            style: const TextStyle(
                color: AppColors.white, fontWeight: FontWeight.bold)),
      ),
    );
  }

  Widget _balanceChip(IconData icon, Color color, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.darkBackground,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 6),
          Text(text,
              style: const TextStyle(color: AppColors.white, fontSize: 13)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// The host's text box on top of the live video
// ---------------------------------------------------------------------------

// Shows what the host wrote, over the video feeds, with a see-through dark
// background. Place it in the video area's Stack, above the stage grid.
// The host (editable) can drag it anywhere and tap it to edit; everyone else
// only sees it (touches pass through to the video below).
class LiveTextBox extends StatefulWidget {
  final LiveOverlay overlay;
  final bool editable;
  final void Function(double x, double y)? onMoved; // when a drag ends
  final VoidCallback? onTap;

  const LiveTextBox({
    super.key,
    required this.overlay,
    this.editable = false,
    this.onMoved,
    this.onTap,
  });

  @override
  State<LiveTextBox> createState() => _LiveTextBoxState();
}

class _LiveTextBoxState extends State<LiveTextBox> {
  BuildContext? _boxContext; // the box, to measure it when a drag starts
  double _x = 0.5;
  double _y = 0.6;
  bool _dragging = false;
  Size _free = Size.zero; // area minus the box: what the box can travel

  @override
  void initState() {
    super.initState();
    _x = widget.overlay.x;
    _y = widget.overlay.y;
  }

  @override
  void didUpdateWidget(LiveTextBox old) {
    super.didUpdateWidget(old);
    if (!_dragging) {
      _x = widget.overlay.x;
      _y = widget.overlay.y;
    }
  }

  void _dragStart(Size area) {
    final renderObject = _boxContext?.findRenderObject();
    final box = renderObject is RenderBox && renderObject.hasSize
        ? renderObject.size
        : Size.zero;
    _free = Size(
      (area.width - box.width).clamp(1.0, double.infinity),
      (area.height - box.height).clamp(1.0, double.infinity),
    );
    setState(() => _dragging = true);
  }

  void _dragUpdate(DragUpdateDetails d) {
    setState(() {
      _x = (_x + d.delta.dx / _free.width).clamp(0.0, 1.0);
      _y = (_y + d.delta.dy / _free.height).clamp(0.0, 1.0);
    });
  }

  void _dragEnd() {
    setState(() => _dragging = false);
    widget.onMoved?.call(_x, _y);
  }

  Widget _box(double maxWidth) {
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.42),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: Colors.white.withOpacity(_dragging ? 0.45 : 0.14)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.editable) ...[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.open_with_rounded, color: AppColors.gold, size: 12),
                SizedBox(width: 4),
                Text('DRAG TO MOVE',
                    style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 10,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 4),
          ],
          Text(
            widget.overlay.text,
            style: const TextStyle(
                color: AppColors.white, fontSize: 13, height: 1.35),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final show = !widget.overlay.isEmpty;
    return LayoutBuilder(builder: (context, c) {
      final area = Size(c.maxWidth, c.maxHeight);
      final maxWidth = (area.width - 16).clamp(60.0, 230.0);
      Widget content = show
          ? Builder(builder: (ctx) {
              _boxContext = ctx;
              return _box(maxWidth);
            })
          : const SizedBox.shrink();
      if (show && widget.editable) {
        content = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onPanStart: (_) => _dragStart(area),
          onPanUpdate: _dragUpdate,
          onPanEnd: (_) => _dragEnd(),
          onPanCancel: _dragEnd,
          child: content,
        );
      }
      // Align places the box at the same share of the free space on every
      // phone size: left = x * (width - box width).
      return IgnorePointer(
        ignoring: !widget.editable,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: AnimatedAlign(
            duration: _dragging
                ? Duration.zero
                : const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment(_x * 2 - 1, _y * 2 - 1),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                    scale: Tween<double>(begin: 0.92, end: 1).animate(animation),
                    child: child),
              ),
              child: KeyedSubtree(
                key: ValueKey(show ? 'box' : 'none'),
                child: content,
              ),
            ),
          ),
        ),
      );
    });
  }
}
