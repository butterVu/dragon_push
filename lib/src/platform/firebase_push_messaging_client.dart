import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../push_message.dart';
import '../push_token.dart';
import 'push_messaging_client.dart';

/// [PushMessagingClient] backed by `firebase_messaging`.
///
/// `Firebase.initializeApp` must have completed before any call.
///
/// Uses the FCM registration token (`getToken`, `onTokenRefresh`,
/// `deleteToken`), deprecated since `firebase_messaging` 17 in favour of
/// `register()`. `register()` yields a Firebase Installation ID instead, and
/// the backend sends with `sendEach({ token })`, which needs the registration
/// token. Move to `register()` only together with the backend.
class FirebasePushMessagingClient implements PushMessagingClient {
  /// Creates a [FirebasePushMessagingClient], using the default
  /// [FirebaseMessaging] instance unless [messaging] is given.
  FirebasePushMessagingClient({FirebaseMessaging? messaging})
    : _injected = messaging;

  final FirebaseMessaging? _injected;

  /// Read on use, so creating the client never fails when Firebase did not
  /// start; each call then fails and `PushService` logs it.
  FirebaseMessaging get _messaging => _injected ?? FirebaseMessaging.instance;
  bool _foregroundOptionsSet = false;

  @override
  Future<PushPermission> permission() async =>
      _toPermission(await _messaging.getNotificationSettings());

  @override
  Future<PushPermission> requestPermission() async =>
      _toPermission(await _messaging.requestPermission());

  @override
  Future<PushToken?> token() async {
    await _disableForegroundPresentation();
    // ignore: deprecated_member_use
    final value = await _messaging.getToken();
    return value == null ? null : _toToken(value);
  }

  @override
  Stream<PushToken> get tokenRefreshes =>
      // ignore: deprecated_member_use
      _messaging.onTokenRefresh.map(_toToken);

  @override
  // ignore: deprecated_member_use
  Future<void> deleteToken() => _messaging.deleteToken();

  @override
  Stream<PushMessage> get foregroundMessages =>
      FirebaseMessaging.onMessage.map(toPushMessage);

  @override
  Stream<PushMessage> get openedMessages =>
      FirebaseMessaging.onMessageOpenedApp.map(toPushMessage);

  @override
  Future<PushMessage?> initialMessage() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : toPushMessage(message);
  }

  /// Converts an FCM [message] into a [PushMessage].
  static PushMessage toPushMessage(RemoteMessage message) =>
      PushMessage.fromRemote(
        title: message.notification?.title,
        body: message.notification?.body,
        data: message.data,
      );

  /// Stops iOS from showing foreground messages itself, since
  /// [LocalNotifier] shows them; otherwise they would appear twice.
  Future<void> _disableForegroundPresentation() async {
    if (_foregroundOptionsSet) return;
    await _messaging.setForegroundNotificationPresentationOptions();
    _foregroundOptionsSet = true;
  }

  static PushToken _toToken(String value) =>
      PushToken(value: value, platform: _platform());

  static PushPlatform _platform() => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.macOS => PushPlatform.ios,
    _ => PushPlatform.android,
  };

  static PushPermission _toPermission(NotificationSettings settings) =>
      switch (settings.authorizationStatus) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional => PushPermission.granted,
        AuthorizationStatus.notDetermined => PushPermission.notDetermined,
        AuthorizationStatus.denied ||
        AuthorizationStatus.deniedPermanently => PushPermission.denied,
      };
}
