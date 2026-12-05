import 'package:flutter/material.dart';

import '../model/profile_model.dart';
import '../screens/colors.dart';
import '../screens/user/follow_list_screen.dart';
import '../service/api_service.dart';
import '../service/profile_service.dart';
import 'common_widgets.dart';

// "1.2K" style number for the profile counts.
String profileCount(int n) => formatFollowCount(n);

// Opens the Followers (tab 0) or Following (tab 1) list of a person.
void openFollowList(
  BuildContext context, {
  required int userId,
  required String name,
  required int tab,
  int? followersCount,
  int? followingCount,
}) {
  Navigator.pushNamed(
    context,
    '/follow-list',
    arguments: FollowListArgs(
      userId: userId,
      name: name,
      initialTab: tab,
      followersCount: followersCount,
      followingCount: followingCount,
    ),
  );
}

// Followers and Following numbers side by side, like TikTok. Each number can
// be tapped to open its list.
class ProfileStatsRow extends StatelessWidget {
  final String followers;
  final String following;
  final VoidCallback onFollowers;
  final VoidCallback onFollowing;

  const ProfileStatsRow({
    super.key,
    required this.followers,
    required this.following,
    required this.onFollowers,
    required this.onFollowing,
  });

  Widget _stat(String value, String label, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: const TextStyle(
                  color: AppColors.darkBackground,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(color: AppColors.softGrey, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _stat(following, 'Following', onFollowing),
        Container(
          width: 1,
          height: 30,
          color: AppColors.softPink,
        ),
        _stat(followers, 'Followers', onFollowers),
      ],
    );
  }
}

// The bio on a profile. Nothing is shown when there is no bio (other people
// see no empty box). On your own profile: a pencil next to the text, or a
// "+ Add bio" button when it is empty. [onSaved] gets the updated profile.
class ProfileBio extends StatelessWidget {
  final String? bio;
  final bool editable;
  final ValueChanged<ProfileModel>? onSaved;

  const ProfileBio({
    super.key,
    required this.bio,
    this.editable = false,
    this.onSaved,
  });

  bool get _hasBio => bio != null && bio!.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    if (!_hasBio) {
      if (!editable) return const SizedBox.shrink();
      return GestureDetector(
        onTap: () => _edit(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.softPink,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_rounded, color: AppColors.primaryPink, size: 18),
              SizedBox(width: 4),
              Text(
                'Add bio',
                style: TextStyle(
                  color: AppColors.deepPink,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: Text(
            bio!.trim(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.darkBackground,
              fontSize: 14,
              height: 1.35,
            ),
          ),
        ),
        if (editable) ...[
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () => _edit(context),
            child: const Padding(
              padding: EdgeInsets.all(2),
              child: Icon(Icons.edit_rounded,
                  color: AppColors.primaryPink, size: 18),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _edit(BuildContext context) async {
    final updated = await showModalBottomSheet<ProfileModel>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _BioEditor(initial: bio ?? ''),
    );
    if (updated != null) onSaved?.call(updated);
  }
}

class _BioEditor extends StatefulWidget {
  final String initial;
  const _BioEditor({required this.initial});

  @override
  State<_BioEditor> createState() => _BioEditorState();
}

class _BioEditorState extends State<_BioEditor> {
  static const int _maxLength = 300;

  late final TextEditingController _controller =
      TextEditingController(text: widget.initial.trim());
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final text = _controller.text.trim();
    if (text == widget.initial.trim()) {
      Navigator.pop(context);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final profile = await ProfileService.updateMyProfile(bio: text);
      if (!mounted) return;
      Navigator.pop(context, profile);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (!e.sessionExpired) _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save your bio. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Lifts the sheet above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: EdgeInsets.fromLTRB(
            20, 14, 20, 20 + MediaQuery.of(context).viewPadding.bottom),
        decoration: const BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            const Text(
              'Your bio',
              style: TextStyle(
                color: AppColors.deepPink,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: _maxLength,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Tell people about yourself',
                filled: true,
                fillColor: AppColors.blushBackground,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(_error!,
                  style: const TextStyle(
                      color: AppColors.primaryPink, fontSize: 13)),
            ],
            const SizedBox(height: 12),
            PinkButton(
              text: 'Save',
              width: double.infinity,
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
