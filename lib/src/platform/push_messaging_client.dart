import '../push_message.dart';
import '../push_token.dart';

/// The parts of Firebase Cloud Messaging the push service uses.
abstract interface class PushMessagingClient {
  /// Current notification permission, without asking the user.
  Future<PushPermission> permission();

  /// Asks the user for the notification permission.
  Future<PushPermission> requestPermission();

  /// The FCM token of this device, `null` when FCM cannot give one.
  Future<PushToken?> token();

  /// New tokens issued by FCM.
  Stream<PushToken> get tokenRefreshes;

  /// Deletes the token so the next sign-in gets a fresh one.
  Future<void> deleteToken();

  /// Messages received while the app is in the foreground.
  Stream<PushMessage> get foregroundMessages;

  /// Notifications tapped while the app was in the background.
  Stream<PushMessage> get openedMessages;

  /// The notification tapped to launch the app from terminated, if any.
  Future<PushMessage?> initialMessage();
}
