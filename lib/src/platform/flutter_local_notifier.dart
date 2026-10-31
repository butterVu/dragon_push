import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../push_channel.dart';
import '../push_message.dart';
import 'local_notifier.dart';

/// [LocalNotifier] backed by `flutter_local_notifications`.
class FlutterLocalNotifier implements LocalNotifier {
  /// Creates a [FlutterLocalNotifier].
  ///
  /// [androidIcon] is the drawable used for notifications on Android,
  /// the launcher icon by default.
  FlutterLocalNotifier({
    FlutterLocalNotificationsPlugin? plugin,
    this._androidIcon = '@mipmap/ic_launcher',
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  final String _androidIcon;
  final _taps = StreamController<PushMessage>.broadcast();
  final _channels = <String, PushChannel>{};
  int _nextId = 0;

  @override
  Stream<PushMessage> get taps => _taps.stream;

  @override
  Future<void> initialize(List<PushChannel> channels) async {
    await _plugin.initialize(
      settings: InitializationSettings(
        android: AndroidInitializationSettings(_androidIcon),
        // The permission is asked through FCM, never here.
        iOS: const DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final message = PushMessage.fromPayload(response.payload);
        if (message != null) _taps.add(message);
      },
    );
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    for (final channel in channels) {
      _channels[channel.id] = channel;
      await android?.createNotificationChannel(
        AndroidNotificationChannel(
          channel.id,
          channel.name,
          importance: _importance(channel.importance),
        ),
      );
    }
  }

  @override
  Future<void> show(PushMessage message) {
    final channel =
        _channels[message.channelId] ?? _channels.values.firstOrNull;
    return _plugin.show(
      id: _nextId++,
      title: message.title,
      body: message.body,
      payload: message.toPayload(),
      notificationDetails: NotificationDetails(
        android: channel == null
            ? null
            : AndroidNotificationDetails(
                channel.id,
                channel.name,
                importance: _importance(channel.importance),
                priority: _priority(channel.importance),
              ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: true,
        ),
      ),
    );
  }

  @override
  Future<PushMessage?> launchMessage() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    return PushMessage.fromPayload(details.notificationResponse?.payload);
  }

  static Importance _importance(PushImportance importance) =>
      switch (importance) {
        PushImportance.low => Importance.low,
        PushImportance.normal => Importance.defaultImportance,
        PushImportance.high => Importance.high,
      };

  static Priority _priority(PushImportance importance) => switch (importance) {
    PushImportance.low => Priority.low,
    PushImportance.normal => Priority.defaultPriority,
    // Heads-up on Android 7.1 and lower.
    PushImportance.high => Priority.high,
  };
}
