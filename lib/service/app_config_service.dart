import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../screens/colors.dart';

import 'api_service.dart';

// What the admin controls from the dashboard without a new release:
//  * the arrangement of the video tiles for each number of people (Layouts);
//  * the "new version available" prompt (App update).
// Both come from GET /app/config (no sign-in needed).
class AppConfigService {
  static const MethodChannel _device =
      MethodChannel('com.modellive.app/device');

  // The admin's choice per head-count ("2" -> "side", ...). Missing entries
  // fall back to the defaults below.
  static Map<int, String> _layouts = {};

  static const Map<int, String> _defaults = {
    2: 'side',
    3: 'column',
    4: 'host_grid',
    5: 'host_grid',
    6: 'host_grid',
    7: 'host_grid',
    8: 'host_grid',
    9: 'host_grid',
  };

  // The arrangement to use for [people] people on stage.
  static String layoutFor(int people) =>
      _layouts[people] ?? _defaults[people] ?? 'host_grid';

  static bool _updateEnabled = false;
  static String _updateUrl = '';
  static int _updateVersion = 0;

  // Downloads the settings. Never throws: on a problem the last known values stay.
  static Future<void> refresh() async {
    try {
      final response = await ApiService.get('/app/config', requiresAuth: false);
      final data = response['data'];
      if (data is! Map) return;
      final layouts = data['layouts'];
      if (layouts is Map) {
        final next = <int, String>{};
        layouts.forEach((key, value) {
          final people = int.tryParse(key.toString());
          if (people != null && value is String) next[people] = value;
        });
        _layouts = next;
      }
      final update = data['update'];
      if (update is Map) {
        _updateEnabled = update['enabled'] == true;
        _updateUrl = (update['url'] ?? '').toString();
        _updateVersion = int.tryParse((update['version'] ?? '0').toString()) ?? 0;
      }
    } catch (_) {}
  }

  // The build number of the installed app (0 when it cannot be read).
  static Future<int> installedBuild() async {
    try {
      return await _device.invokeMethod<int>('appBuild') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  // True when the admin turned the prompt on and this app is older than the
  // newest version. Once the app is updated this is false for good.
  static Future<bool> updateAvailable() async {
    if (!_updateEnabled || _updateUrl.isEmpty || _updateVersion <= 0) {
      return false;
    }
    final installed = await installedBuild();
    return installed > 0 && installed < _updateVersion;
  }

  // Opens the Play Store link.
  static Future<void> openUpdateLink() async {
    try {
      await _device.invokeMethod<void>('openUrl', _updateUrl);
    } catch (_) {}
  }
}

// Shows the "New version available" dialog when the admin turned it on and
// this app is older than the newest version. It checks when the app opens,
// whenever the app comes back to the front and every few minutes while it is
// in use. "Skip for now" closes it until the next time the app is opened;
// once the app is updated it never appears again.
class UpdatePrompt with WidgetsBindingObserver {
  static final UpdatePrompt _instance = UpdatePrompt._();
  UpdatePrompt._();

  bool _started = false;
  bool _skipped = false; // for this run of the app only
  bool _showing = false;
  // ignore: unused_field
  Timer? _timer;

  static void start() {
    if (_instance._started) return;
    _instance._started = true;
    WidgetsBinding.instance.addObserver(_instance);
    _instance._timer = Timer.periodic(
        const Duration(minutes: 5), (_) => _instance._check());
    Future<void>.delayed(const Duration(seconds: 2), _instance._check);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  bool _checking = false;

  Future<void> _check() async {
    if (_skipped || _showing || _checking) return;
    _checking = true;
    try {
      await AppConfigService.refresh();
      if (_skipped || _showing) return;
      if (!await AppConfigService.updateAvailable()) return;
    } finally {
      _checking = false;
    }
    if (_showing) return;
    final context = ApiService.navigatorKey.currentContext;
    if (context == null || !context.mounted) return;
    _showing = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: AppColors.darkSurface,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            icon: const Icon(Icons.system_update_rounded,
                color: AppColors.primaryPink, size: 40),
            title: const Text('New version available',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: AppColors.white, fontWeight: FontWeight.bold)),
            content: const Text('Please update to continue.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.softGrey, height: 1.4)),
            actionsAlignment: MainAxisAlignment.center,
            actionsOverflowAlignment: OverflowBarAlignment.center,
            actions: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: AppConfigService.openUpdateLink,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryPink,
                    foregroundColor: AppColors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Update',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              TextButton(
                onPressed: () {
                  _skipped = true;
                  Navigator.of(dialogContext).pop();
                },
                child: const Text('Skip for now',
                    style: TextStyle(color: AppColors.softGrey)),
              ),
            ],
          ),
        ),
      );
    } finally {
      _showing = false;
    }
  }
}
