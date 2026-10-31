import 'platform/firebase_push_messaging_client.dart';
import 'platform/flutter_local_notifier.dart';
import 'push_channel.dart';
import 'push_service.dart';
import 'push_token.dart';

/// Entry point of the package.
abstract final class DragonPush {
  /// Creates the [PushService] backed by Firebase Cloud Messaging.
  ///
  /// Call it after `Firebase.initializeApp`. [registrar] sends the token to
  /// the app's server; [channels] are the Android channels to create, the
  /// first one being used when a message names no channel.
  /// [androidIcon] is the drawable of foreground notifications on Android.
  static PushService create({
    required PushTokenRegistrar registrar,
    List<PushChannel> channels = const [],
    String androidIcon = '@mipmap/ic_launcher',
  }) => DefaultPushService(
    messaging: FirebasePushMessagingClient(),
    notifier: FlutterLocalNotifier(androidIcon: androidIcon),
    registrar: registrar,
    channels: channels,
  );
}
