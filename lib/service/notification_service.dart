import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import '../model/notification_model.dart';
import 'api_service.dart';

class NotificationService {
  // ---------- REST ----------

  // An empty list means there are no notifications.
  static Future<({List<NotificationModel> notifications, int unreadCount})>
      getNotifications({int page = 1, int perPage = 20}) async {
    final response = await ApiService.get('/notifications', query: {
      'page': page.toString(),
      'per_page': perPage.toString(),
    });
    final data = response['data'];

    List<NotificationModel> notifications = [];
    for (var item in data['notifications']) {
      notifications.add(NotificationModel.fromJson(item));
    }

    return (
      notifications: notifications,
      unreadCount: data['unread_count'] as int,
    );
  }

  static Future<NotificationModel> markNotificationAsRead({
    required int notificationId,
  }) async {
    final response =
        await ApiService.post('/notifications/$notificationId/read');
    return NotificationModel.fromJson(response['data']['notification']);
  }

  // Returns the new unread count (0).
  static Future<int> markAllNotificationsAsRead() async {
    final response = await ApiService.post('/notifications/read-all');
    return response['data']['unread_count'];
  }

  // ---------- Socket.IO ----------
  // Uses its own connection, so it never interferes with the live-stream or
  // message connections. Events are live-only: after a reconnect, call
  // getNotifications() again.

  static io.Socket? _socket;
  static void Function(NotificationModel notification)? _listener;
  static void Function(Map<String, dynamic> change)? _feedListener;
  static void Function()? _reconnectListener;
  static bool _connectedOnce = false;

  // Opens the connection once (if needed) and attaches the listeners.
  static Future<void> _ensureSocket() async {
    if (_socket == null) {
      try {
        await ApiService.ensureSession(); // renews an expired token first
      } on ApiException catch (e) {
        if (e.sessionExpired) rethrow;
      }
      final token = await ApiService.getAccessToken();
      if (token == null) {
        throw ApiException('Session expired.',
            statusCode: 401, sessionExpired: true);
      }

      // Same host as the REST API (path /socket.io).
      final serverUrl = Uri.parse(ApiService.baseUrl).origin;

      final socket = io.io(
        serverUrl,
        io.OptionBuilder()
            .setTransports(['websocket'])
            .setAuthFn((callback) async {
              String? fresh;
              try {
                fresh = await ApiService.getFreshAccessToken();
              } catch (_) {}
              callback({'token': fresh ?? token});
            })
            .disableAutoConnect()
            .build(),
      );
      _connectedOnce = false;
      // Events are live-only: after the connection came back, tell the
      // screen so it can reload what it missed.
      socket.onConnect((_) {
        if (_connectedOnce) _reconnectListener?.call();
        _connectedOnce = true;
      });
      _socket = socket;
      socket.connect();
    }

    _socket!.off('notification:new');
    _socket!.on('notification:new', (data) {
      _listener?.call(NotificationModel.fromJson(Map<String, dynamic>.from(data)));
    });
    _socket!.off('feed:changed');
    _socket!.on('feed:changed', (data) {
      if (data is Map) {
        _feedListener?.call(Map<String, dynamic>.from(data));
      }
    });
  }

  // Connects (if needed) and listens for "notification:new".
  // Calling it again replaces the previous listener, so there are no duplicates.
  static Future<void> listenForNotifications(
    void Function(NotificationModel notification) callback,
  ) async {
    _listener = callback;
    await _ensureSocket();
  }

  // Connects (if needed) and listens for "feed:changed": a live started or
  // ended, or a post was created or deleted. [onChange] gets the payload
  // ({"reason": ..., ...}); [onReconnected] runs when the connection came
  // back after a drop (events sent meanwhile were missed).
  static Future<void> listenForFeed(
    void Function(Map<String, dynamic> change) onChange, {
    void Function()? onReconnected,
  }) async {
    _feedListener = onChange;
    _reconnectListener = onReconnected;
    await _ensureSocket();
  }

  static void stopListeningForFeed() {
    _feedListener = null;
    _reconnectListener = null;
    _socket?.off('feed:changed');
  }

  // Removes the listeners and closes this connection.
  static void stopListening() {
    _listener = null;
    _feedListener = null;
    _reconnectListener = null;
    _socket?.off('notification:new');
    _socket?.off('feed:changed');
    _socket?.dispose();
    _socket = null;
    _connectedOnce = false;
  }
}
