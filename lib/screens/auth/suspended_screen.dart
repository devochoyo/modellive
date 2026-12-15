import 'package:flutter/material.dart';

import '../../service/account_gate.dart';
import '../../service/api_service.dart';
import '../../widget/blocked_page.dart';
import '../colors.dart';

// Shown when an admin suspended the account. When the person opens the app
// again it quietly asks the server, so a restored account goes straight home.
class SuspendedScreen extends StatefulWidget {
  const SuspendedScreen({super.key});

  @override
  State<SuspendedScreen> createState() => _SuspendedScreenState();
}

class _SuspendedScreenState extends State<SuspendedScreen> {
  String? _reason;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    AccountGate.suspendedPageOpen = true;
    _load();
  }

  @override
  void dispose() {
    AccountGate.suspendedPageOpen = false;
    super.dispose();
  }

  Future<void> _load() async {
    final reason = await AccountGate.suspensionReason();
    if (mounted) setState(() => _reason = reason);
    // Is the account active again? (Only possible while still logged in.)
    try {
      if (await ApiService.getAccessToken() == null) return;
      await ApiService.get('/users/me');
      await AccountGate.clearSuspension();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
    } catch (_) {
      // Still suspended (or offline): stay on this page.
    }
  }

  Future<void> _logOut() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    await ApiService.clearTokens();
    await AccountGate.clearSuspension();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: BlockedPage(
        icon: Icons.gpp_maybe_outlined,
        title: 'Your account has been suspended',
        message: 'An admin suspended your account after reviewing its activity.',
        children: [
          if (_reason != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              decoration: BoxDecoration(
                color: AppColors.darkSurface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'REASON FROM ADMIN',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.55),
                      fontSize: 12,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _reason!,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ],
              ),
            ),
          if (_reason != null) const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: OutlinedButton(
              onPressed: _loggingOut ? null : _logOut,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(27)),
              ),
              child: const Text('Log out',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}
