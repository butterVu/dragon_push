import '../push_channel.dart';
import '../push_message.dart';

/// Shows notifications from the app itself, used while it is in the
/// foreground because FCM does not show them then.
abstract interface class LocalNotifier {
  /// Prepares the plugin and creates the Android [channels].
  Future<void> initialize(List<PushChannel> channels);

  /// Shows [message] as a system notification.
  Future<void> show(PushMessage message);

  /// Local notifications tapped while the app is running.
  Stream<PushMessage> get taps;

  /// The local notification tapped to launch the app, if any.
  Future<PushMessage?> launchMessage();
}
