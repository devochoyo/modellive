import 'package:flutter/material.dart';

import '../../model/profile_model.dart';
import '../../service/api_service.dart';
import '../../service/auth_service.dart';
import '../../service/profile_service.dart';
import '../../widget/common_widgets.dart';
import '../colors.dart';

// Edit your name, username, email and password. Open it with:
//   Navigator.pushNamed(context, '/edit-profile', arguments: profileModel)
// It pops with true when something was saved, so the caller can reload.
//
// Two separate actions, like the backend:
//   - "Save changes": PUT /users/me (name, username, email). Changing the
//     email also asks for the current password.
//   - "Change password": POST /auth/change-password.
class EditProfileScreen extends StatefulWidget {
  final ProfileModel? profile;

  const EditProfileScreen({super.key, this.profile});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _profileFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _emailPasswordController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  ProfileModel? _profile;
  bool _loading = true;
  String? _loadError;

  bool _saving = false;
  bool _changingPassword = false;
  bool _savedSomething = false; // tells the caller to reload
  bool _hideEmailPassword = true;
  bool _hideCurrent = true;
  bool _hideNew = true;
  bool _hideConfirm = true;
  String? _profileError;
  String? _passwordError;

  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _usernamePattern = RegExp(r'^[a-z0-9_]{3,30}$');

  @override
  void initState() {
    super.initState();
    final given = widget.profile;
    if (given != null) {
      _fill(given);
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _emailPasswordController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _fill(ProfileModel profile) {
    _profile = profile;
    _nameController.text = profile.fullName ?? '';
    _usernameController.text = profile.username;
    _emailController.text = profile.email ?? '';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final profile = await ProfileService.getMyProfile();
      if (!mounted) return;
      setState(() {
        _fill(profile);
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Could not load your profile. Please try again.';
        _loading = false;
      });
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  bool get _emailChanged {
    final original = (_profile?.email ?? '').trim().toLowerCase();
    return _emailController.text.trim().toLowerCase() != original;
  }

  // ---------- Save name / username / email ----------

  Future<void> _saveProfile() async {
    final profile = _profile;
    if (_saving || profile == null) return;
    if (!_profileFormKey.currentState!.validate()) return;

    final name = _nameController.text.trim();
    final username = _usernameController.text.trim().toLowerCase();
    final email = _emailController.text.trim().toLowerCase();

    // Send only what changed.
    final nameChanged = name != (profile.fullName ?? '');
    final usernameChanged = username != profile.username;
    final emailChanged = _emailChanged;
    if (!nameChanged && !usernameChanged && !emailChanged) {
      _snack('Nothing to save: you have not changed anything.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _profileError = null;
    });
    try {
      final updated = await ProfileService.updateMyProfile(
        fullName: nameChanged ? name : null,
        username: usernameChanged ? username : null,
        email: emailChanged ? email : null,
        currentPassword: emailChanged ? _emailPasswordController.text : null,
      );
      if (!mounted) return;
      setState(() {
        _fill(updated);
        _emailPasswordController.clear();
        _saving = false;
        _savedSomething = true;
      });
      _snack('Your profile was updated.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (!e.sessionExpired) _profileError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _profileError = 'Something went wrong. Please try again.';
      });
    }
  }

  // ---------- Change password ----------

  Future<void> _changePassword() async {
    if (_changingPassword) return;
    if (!_passwordFormKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _changingPassword = true;
      _passwordError = null;
    });
    try {
      await AuthService.changePassword(
        currentPassword: _currentPasswordController.text,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      setState(() {
        _changingPassword = false;
        _currentPasswordController.clear();
        _newPasswordController.clear();
        _confirmPasswordController.clear();
      });
      _snack('Your password was changed.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _changingPassword = false;
        if (!e.sessionExpired) _passwordError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _changingPassword = false;
        _passwordError = 'Something went wrong. Please try again.';
      });
    }
  }

  // ---------- Build ----------

  InputDecoration _decoration({
    required String label,
    required IconData icon,
    Widget? suffix,
  }) {
    OutlineInputBorder border(Color color, [double width = 1]) {
      return OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );
    }

    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: AppColors.softGrey, fontSize: 14),
      prefixIcon: Icon(icon, color: AppColors.softGrey, size: 22),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.blushBackground,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      enabledBorder: border(AppColors.softPink),
      focusedBorder: border(AppColors.primaryPink, 1.5),
      errorBorder: border(Colors.red.shade400),
      focusedErrorBorder: border(Colors.red.shade400, 1.5),
    );
  }

  Widget _eye(bool hidden, VoidCallback onTap) {
    return IconButton(
      icon: Icon(
        hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        color: AppColors.softGrey,
        size: 22,
      ),
      onPressed: onTap,
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.deepPink,
          fontSize: 17,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _errorBox(String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message,
          style: TextStyle(color: Colors.red.shade700, fontSize: 13)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      // The caller reloads the profile when something was saved.
      onWillPop: () async {
        Navigator.pop(context, _savedSomething);
        return false;
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        appBar: AppBar(
          backgroundColor: AppColors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: AppColors.deepPink, size: 22),
            onPressed: () => Navigator.pop(context, _savedSomething),
          ),
          title: const Text('Edit Profile',
              style: TextStyle(
                  color: AppColors.deepPink, fontWeight: FontWeight.bold)),
        ),
        body: SafeArea(child: _buildBody()),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const LoadingView(message: 'Loading your profile...');
    }
    if (_loadError != null || _profile == null) {
      return ErrorRetryView(
        message: _loadError ?? 'Could not load your profile.',
        retrying: false,
        onRetry: _load,
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildProfileForm(),
              const SizedBox(height: 32),
              _buildPasswordForm(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfileForm() {
    return Form(
      key: _profileFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle('Your details'),
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            decoration:
                _decoration(label: 'Full name', icon: Icons.person_outline),
            validator: (value) {
              final text = (value ?? '').trim();
              if (text.length < 2 || text.length > 120) {
                return 'Enter a name between 2 and 120 characters.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _usernameController,
            autocorrect: false,
            decoration: _decoration(
                label: 'Username', icon: Icons.alternate_email_rounded),
            validator: (value) {
              final text = (value ?? '').trim().toLowerCase();
              if (!_usernamePattern.hasMatch(text)) {
                return '3-30 characters: letters, numbers and underscores.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            onChanged: (_) => setState(() {}), // shows the password box
            decoration:
                _decoration(label: 'Email', icon: Icons.mail_outline_rounded),
            validator: (value) {
              final text = (value ?? '').trim();
              if (!_emailPattern.hasMatch(text)) {
                return 'Enter a valid email address.';
              }
              return null;
            },
          ),
          // Only needed when the email is being changed.
          if (_emailChanged) ...[
            const SizedBox(height: 14),
            TextFormField(
              controller: _emailPasswordController,
              obscureText: _hideEmailPassword,
              decoration: _decoration(
                label: 'Current password (to change email)',
                icon: Icons.lock_outline_rounded,
                suffix: _eye(_hideEmailPassword,
                    () => setState(() => _hideEmailPassword = !_hideEmailPassword)),
              ),
              validator: (value) {
                if (_emailChanged && (value == null || value.isEmpty)) {
                  return 'Enter your current password to change your email.';
                }
                return null;
              },
            ),
          ],
          const SizedBox(height: 16),
          if (_profileError != null) _errorBox(_profileError!),
          PinkButton(
            text: 'Save changes',
            loading: _saving,
            onPressed: _saveProfile,
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordForm() {
    return Form(
      key: _passwordFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionTitle('Change password'),
          TextFormField(
            controller: _currentPasswordController,
            obscureText: _hideCurrent,
            decoration: _decoration(
              label: 'Current password',
              icon: Icons.lock_outline_rounded,
              suffix: _eye(
                  _hideCurrent, () => setState(() => _hideCurrent = !_hideCurrent)),
            ),
            validator: (value) => (value == null || value.isEmpty)
                ? 'Enter your current password.'
                : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _newPasswordController,
            obscureText: _hideNew,
            decoration: _decoration(
              label: 'New password',
              icon: Icons.lock_rounded,
              suffix: _eye(_hideNew, () => setState(() => _hideNew = !_hideNew)),
            ),
            validator: (value) {
              if (value == null || value.length < 8) {
                return 'Use at least 8 characters.';
              }
              if (value == _currentPasswordController.text) {
                return 'Choose a different password from the current one.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: _hideConfirm,
            decoration: _decoration(
              label: 'Confirm new password',
              icon: Icons.lock_rounded,
              suffix: _eye(
                  _hideConfirm, () => setState(() => _hideConfirm = !_hideConfirm)),
            ),
            validator: (value) => value != _newPasswordController.text
                ? 'The passwords do not match.'
                : null,
          ),
          const SizedBox(height: 16),
          if (_passwordError != null) _errorBox(_passwordError!),
          PinkButton(
            text: 'Change password',
            loading: _changingPassword,
            onPressed: _changePassword,
          ),
        ],
      ),
    );
  }
}
