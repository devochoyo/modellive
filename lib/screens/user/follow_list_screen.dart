import 'package:flutter/material.dart';

import '../../model/user_model.dart';
import '../../service/api_service.dart';
import '../../service/follow_service.dart';
import '../../service/profile_service.dart';
import '../../widget/common_widgets.dart';
import '../colors.dart';

// What the Followers / Following screen needs. Open it with:
//   Navigator.pushNamed(context, '/follow-list',
//       arguments: FollowListArgs(userId: 7, name: 'Ann', initialTab: 0));
// initialTab: 0 = Followers, 1 = Following.
class FollowListArgs {
  final int userId;
  final String name;
  final int initialTab;
  final int? followersCount;
  final int? followingCount;

  const FollowListArgs({
    required this.userId,
    required this.name,
    this.initialTab = 0,
    this.followersCount,
    this.followingCount,
  });
}

// "1.2K" style counts for the tab titles.
String formatFollowCount(int n) {
  if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
  if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
  return n.toString();
}

// A person's followers and the people they follow, like TikTok: two tabs,
// each row opens the profile and has its own Follow button.
class FollowListScreen extends StatefulWidget {
  final FollowListArgs args;

  const FollowListScreen({super.key, required this.args});

  @override
  State<FollowListScreen> createState() => _FollowListScreenState();
}

class _FollowListScreenState extends State<FollowListScreen> {
  int? _myId; // no Follow button on your own row

  @override
  void initState() {
    super.initState();
    _loadMyId();
  }

  Future<void> _loadMyId() async {
    try {
      final me = await ProfileService.getMyProfile();
      if (!mounted) return;
      setState(() => _myId = me.id);
    } catch (_) {
      // Without it your own row would simply show a Follow button.
    }
  }

  String _tabTitle(String label, int? count) =>
      count == null ? label : '$label ${formatFollowCount(count)}';

  @override
  Widget build(BuildContext context) {
    final args = widget.args;
    return DefaultTabController(
      length: 2,
      initialIndex: args.initialTab == 1 ? 1 : 0,
      child: Scaffold(
        backgroundColor: AppColors.blushBackground,
        appBar: AppBar(
          backgroundColor: AppColors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: AppColors.deepPink, size: 22),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            args.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
                color: AppColors.deepPink, fontWeight: FontWeight.bold),
          ),
          bottom: TabBar(
            indicatorColor: AppColors.primaryPink,
            labelColor: AppColors.deepPink,
            unselectedLabelColor: AppColors.softGrey,
            labelStyle:
                const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            tabs: [
              Tab(text: _tabTitle('Followers', args.followersCount)),
              Tab(text: _tabTitle('Following', args.followingCount)),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _FollowTab(userId: args.userId, followers: true, myId: _myId),
            _FollowTab(userId: args.userId, followers: false, myId: _myId),
          ],
        ),
      ),
    );
  }
}

// One tab: a page-by-page list of people.
class _FollowTab extends StatefulWidget {
  final int userId;
  final bool followers; // true: followers, false: following
  final int? myId;

  const _FollowTab({
    required this.userId,
    required this.followers,
    required this.myId,
  });

  @override
  State<_FollowTab> createState() => _FollowTabState();
}

class _FollowTabState extends State<_FollowTab>
    with AutomaticKeepAliveClientMixin {
  static const int _perPage = 20;

  final ScrollController _scrollController = ScrollController();
  final List<UserModel> _users = [];
  final Map<int, bool> _followOverride = {};
  final Set<int> _busyIds = {};

  int _page = 1;
  bool _isLoading = true;
  bool _isRetrying = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _errorMessage;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<List<UserModel>> _fetch(int page) {
    return widget.followers
        ? FollowService.getFollowers(
            userId: widget.userId, page: page, perPage: _perPage)
        : FollowService.getFollowing(
            userId: widget.userId, page: page, perPage: _perPage);
  }

  Future<void> _load({bool retry = false}) async {
    if (retry) setState(() => _isRetrying = true);
    try {
      final users = await _fetch(1);
      if (!mounted) return;
      setState(() {
        _users
          ..clear()
          ..addAll(users);
        _page = 1;
        _hasMore = users.length >= _perPage;
        _errorMessage = null;
        _isLoading = false;
        _isRetrying = false;
      });
    } on ApiException catch (e) {
      _failed(e.message);
    } catch (_) {
      _failed('Could not load this list. Please try again.');
    }
  }

  void _failed(String message) {
    if (!mounted) return;
    setState(() {
      _errorMessage = message;
      _isLoading = false;
      _isRetrying = false;
    });
  }

  void _onScroll() {
    if (_scrollController.position.extentAfter < 300) _loadMore();
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore || _isLoading || _errorMessage != null) {
      return;
    }
    setState(() => _isLoadingMore = true);
    try {
      final users = await _fetch(_page + 1);
      if (!mounted) return;
      setState(() {
        final known = _users.map((u) => u.id).toSet();
        _users.addAll(users.where((u) => !known.contains(u.id)));
        _page += 1;
        _hasMore = users.length >= _perPage;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false); // the next scroll tries again
    }
  }

  bool _isFollowing(UserModel user) =>
      _followOverride[user.id] ?? user.isFollowing ?? false;

  Future<void> _toggleFollow(UserModel user) async {
    if (_busyIds.contains(user.id)) return;
    setState(() => _busyIds.add(user.id));
    try {
      final result = _isFollowing(user)
          ? await FollowService.unfollowUser(userId: user.id)
          : await FollowService.followUser(userId: user.id);
      if (!mounted) return;
      setState(() {
        _followOverride[user.id] = result['is_following'] as bool;
        _busyIds.remove(user.id);
      });
    } on ApiException catch (e) {
      _toggleFailed(user.id, e.message);
    } catch (_) {
      _toggleFailed(user.id, 'Something went wrong. Please try again.');
    }
  }

  void _toggleFailed(int userId, String message) {
    if (!mounted) return;
    setState(() => _busyIds.remove(userId));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openProfile(UserModel user) {
    Navigator.pushNamed(context, '/public-profile', arguments: user);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // keeps the tab alive
    if (_isLoading) {
      return const LoadingView(message: 'Loading...');
    }
    if (_errorMessage != null) {
      return ErrorRetryView(
        message: _errorMessage!,
        retrying: _isRetrying,
        onRetry: () => _load(retry: true),
      );
    }
    if (_users.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            widget.followers
                ? 'No followers yet.'
                : 'Not following anyone yet.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.softGrey, fontSize: 15),
          ),
        ),
      );
    }
    return RefreshIndicator(
      color: AppColors.primaryPink,
      onRefresh: _load,
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        itemCount: _users.length + 1,
        separatorBuilder: (context, index) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index == _users.length) {
            return SizedBox(
              height: 40,
              child: _isLoadingMore ? const Center(child: TypingDots()) : null,
            );
          }
          return _buildRow(_users[index]);
        },
      ),
    );
  }

  Widget _buildRow(UserModel user) {
    final name = user.fullName ?? user.username;
    final following = _isFollowing(user);
    final busy = _busyIds.contains(user.id);
    final isMe = user.id == widget.myId;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryPink.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openProfile(user),
              child: Row(
                children: [
                  UserAvatar(url: user.avatarUrl, name: name, radius: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.darkBackground,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '@${user.username}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.softGrey, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!isMe) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: 104,
              height: 38,
              child: ElevatedButton(
                onPressed: busy ? null : () => _toggleFollow(user),
                style: ElevatedButton.styleFrom(
                  elevation: 0,
                  backgroundColor:
                      following ? AppColors.softPink : AppColors.primaryPink,
                  disabledBackgroundColor:
                      following ? AppColors.softPink : AppColors.primaryPink,
                  foregroundColor:
                      following ? AppColors.primaryPink : AppColors.white,
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(19),
                  ),
                ),
                child: busy
                    ? TypingDots(
                        color:
                            following ? AppColors.primaryPink : AppColors.white,
                        dotSize: 6,
                      )
                    : Text(
                        following ? 'Following' : 'Follow',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
