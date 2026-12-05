import 'package:flutter/services.dart';

/// Android FCM transport only; Supabase owns authentication and device grants.
/// Android permission and a verified current session gate token acquisition.
class AndroidPushBridge {
  const AndroidPushBridge();

  static const MethodChannel _channel = MethodChannel('smiunotes/push');

  Future<bool> requestPermission() async =>
      await _channel.invokeMethod<bool>('requestPermission') ?? false;

  Future<bool> notificationsAllowed() async =>
      await _channel.invokeMethod<bool>('notificationsAllowed') ?? false;

  Future<void> openNotificationSettings() =>
      _channel.invokeMethod<void>('openNotificationSettings');

  Future<void> setGuestAnnouncements(bool enabled) =>
      _channel.invokeMethod<void>('setGuestAnnouncements', {'enabled': enabled});

  Future<String> requestToken({
    required bool userOptedIn,
    required bool verifiedSession,
    bool automatic = false,
  }) async {
    if (!userOptedIn || !verifiedSession) {
      throw StateError('Verified sign-in and notification consent required.');
    }
    final token = await _channel.invokeMethod<String>(
      'requestToken', {'consent': true, if (automatic) 'automatic': true},
    );
    if (token == null || token.length < 30 || token.length > 4096 ||
        !RegExp(r'^[A-Za-z0-9:_-]+$').hasMatch(token)) {
      throw const FormatException('Native push token unavailable.');
    }
    return token;
  }

  /// Only call after server-side device unregister succeeds, or after an
  /// explicit local privacy reset when server deletion cannot be reached.
  Future<void> deleteToken() => _channel.invokeMethod<void>('disablePush');
}
