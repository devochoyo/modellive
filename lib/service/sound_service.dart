import 'package:flutter/services.dart';

// The short sounds of a gift: a bright chime when it arrives, then coins being
// counted as the balance goes up. They play on Android through the native
// side (MainActivity); on other systems nothing happens. A sound problem
// must never disturb a live, so every error is ignored.
class SoundService {
  static const MethodChannel _channel =
      MethodChannel('com.modellive.app/device');

  static DateTime _lastChime = DateTime.fromMillisecondsSinceEpoch(0);
  static DateTime _lastCoins = DateTime.fromMillisecondsSinceEpoch(0);

  static Future<void> _play(String name) async {
    try {
      await _channel.invokeMethod<void>('playSound', name);
    } catch (_) {}
  }

  // Call this for every gift ("flower:new") everyone in the live receives.
  // A burst of gifts does not turn into noise: each sound is spaced out.
  static Future<void> giftReceived() async {
    final now = DateTime.now();
    if (now.difference(_lastChime) > const Duration(milliseconds: 450)) {
      _lastChime = now;
      _play('chime');
    }
    if (now.difference(_lastCoins) > const Duration(milliseconds: 1100)) {
      _lastCoins = now;
      Future<void>.delayed(const Duration(milliseconds: 380), () => _play('coins'));
    }
  }

  // Native "keep the screen on" flag, next to the wake lock plugin.
  static Future<void> keepScreenOn(bool on) async {
    try {
      await _channel.invokeMethod<void>('keepScreenOn', on);
    } catch (_) {}
  }
}
