import 'package:wakelock_plus/wakelock_plus.dart';

// Keeps the phone screen on while a live stream is open (host and viewer).
// Several screens can ask at once; the screen is released when the last one
// lets go. Errors are ignored: a failed wake lock must never break a live.
class ScreenAwake {
  static int _holders = 0;

  static Future<void> hold() async {
    _holders++;
    try {
      await WakelockPlus.enable();
    } catch (_) {}
  }

  // Android can drop the flag while the app was in the background.
  static Future<void> reapply() async {
    if (_holders <= 0) return;
    try {
      await WakelockPlus.enable();
    } catch (_) {}
  }

  static Future<void> release() async {
    if (_holders > 0) _holders--;
    if (_holders > 0) return;
    try {
      await WakelockPlus.disable();
    } catch (_) {}
  }
}
