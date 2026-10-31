import 'package:flutter/foundation.dart';

/// Whether the user lets the app show notifications.
enum PushPermission {
  /// Notifications are allowed (also on Android before 13).
  granted,

  /// The user refused; the app never asks again.
  denied,

  /// The user was never asked.
  notDetermined,
}

/// Platform a [PushToken] belongs to, as the server expects it.
enum PushPlatform {
  /// Android.
  android,

  /// iOS.
  ios,
}

/// The FCM token of this device.
@immutable
class PushToken {
  /// Creates a [PushToken].
  const PushToken({required this.value, required this.platform});

  /// The FCM registration token.
  final String value;

  /// Platform of this device.
  final PushPlatform platform;

  @override
  bool operator ==(Object other) =>
      other is PushToken && other.value == value && other.platform == platform;

  @override
  int get hashCode => Object.hash(value, platform);

  @override
  String toString() => 'PushToken(${platform.name})';
}

/// Sends the token of this device to the app's server.
///
/// Each app implements it with its own API, e.g.
/// `PUT /devices/me/push-token` and `DELETE /devices/me/push-token`.
abstract interface class PushTokenRegistrar {
  /// Registers or refreshes [token] for the signed-in user.
  Future<void> register(PushToken token);

  /// Stops sending notifications to this device.
  Future<void> unregister();
}
