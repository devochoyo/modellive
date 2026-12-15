import 'dart:async';

import 'package:wakelock_plus/wakelock_plus.dart';

import 'sound_service.dart';

// Keeps the phone screen on while a live stream is open (host and viewer).
// Several screens can ask at once; the screen is released when the last one
// lets go. Errors are ignored: a failed wake lock must never break a live.
class ScreenAwake {
  static int _holders = 0;
  static Timer? _refresh;

  // The screen is kept on in two ways (the wake lock plugin and a native
  // window flag), and set again every 20 seconds while a live is open.
  static Future<void> _enable() async {
    SoundService.keepScreenOn(true);
    try {
      await WakelockPlus.enable();
    } catch (_) {}
  }

  static Future<void> hold() async {
    _holders++;
    _refresh ??= Timer.periodic(const Duration(seconds: 20), (_) => reapply());
    await _enable();
  }

  // Android can drop the flag while the app was in the background.
  static Future<void> reapply() async {
    if (_holders <= 0) return;
    await _enable();
  }

  static Future<void> release() async {
    if (_holders > 0) _holders--;
    if (_holders > 0) return;
    _refresh?.cancel();
    _refresh = null;
    SoundService.keepScreenOn(false);
    try {
      await WakelockPlus.disable();
    } catch (_) {}
  }
}
