import 'package:shared_preferences/shared_preferences.dart';

// Remembers, on this phone, two things that must survive closing the app:
// - the person said they are under 18 (no account can be created here), and
// - an admin suspended the account (and why).
// The start screen reads these first, so the right page opens every time.
class AccountGate {
  static const String _underageKey = 'underage_blocked';
  static const String _suspendedKey = 'account_suspended';
  static const String _reasonKey = 'suspension_reason';

  // True while the "suspended" page is on screen (so it is not opened twice).
  static bool suspendedPageOpen = false;

  static Future<bool> isUnderageBlocked() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_underageKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> blockUnderage() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_underageKey, true);
  }

  static Future<bool> isSuspended() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_suspendedKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> suspensionReason() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final reason = prefs.getString(_reasonKey);
      return (reason == null || reason.trim().isEmpty) ? null : reason;
    } catch (_) {
      return null;
    }
  }

  static Future<void> markSuspended(String? reason) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_suspendedKey, true);
      if (reason != null && reason.trim().isNotEmpty) {
        await prefs.setString(_reasonKey, reason.trim());
      } else {
        await prefs.remove(_reasonKey);
      }
    } catch (_) {}
  }

  static Future<void> clearSuspension() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_suspendedKey);
      await prefs.remove(_reasonKey);
    } catch (_) {}
  }
}
