import 'dart:async';
import 'dart:developer' as developer;

import 'platform/local_notifier.dart';
import 'platform/push_messaging_client.dart';
import 'push_channel.dart';
import 'push_message.dart';
import 'push_token.dart';

/// Push notifications of the signed-in user.
///
/// Call [start] after sign-in (and on every app launch while signed in) and
/// [stop] before sign-out. Listen to [opened] before calling [start] so no
/// tap is missed.
abstract interface class PushService {
  /// Asks for the permission once, registers the token with the server and
  /// shows foreground notifications. Does nothing when the user refused.
  ///
  /// Never throws; failures are logged.
  Future<void> start();

  /// Unregisters this device and deletes its token. Never throws.
  Future<void> stop();

  /// Notifications the user tapped while the app was running.
  Stream<PushMessage> get opened;

  /// The notification tapped to launch the app; returns it only once.
  Future<PushMessage?> takeInitialMessage();
}

/// [PushService] built on a [PushMessagingClient] and a [LocalNotifier].
class DefaultPushService implements PushService {
  /// Creates a [DefaultPushService] creating the Android [channels].
  DefaultPushService({
    required this._messaging,
    required this._notifier,
    required this._registrar,
    this._channels = const [],
  });

  final PushMessagingClient _messaging;
  final LocalNotifier _notifier;
  final PushTokenRegistrar _registrar;
  final List<PushChannel> _channels;

  final _opened = StreamController<PushMessage>.broadcast();
  final _subscriptions = <StreamSubscription<Object?>>[];
  Future<void>? _starting;
  bool _notifierReady = false;
  bool _initialTaken = false;
  String? _registeredToken;

  @override
  Stream<PushMessage> get opened => _opened.stream;

  @override
  Future<void> start() => _starting ??= _startSafely();

  @override
  Future<void> stop() async {
    await _starting;
    _starting = null;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    _registeredToken = null;
    await _guard('Unregistering the token', _registrar.unregister);
    await _guard('Deleting the token', _messaging.deleteToken);
  }

  @override
  Future<PushMessage?> takeInitialMessage() async {
    if (_initialTaken) return null;
    _initialTaken = true;
    return await _guard(
          'Reading the launch message',
          _messaging.initialMessage,
        ) ??
        await _guard(
          'Reading the local launch message',
          _notifier.launchMessage,
        );
  }

  /// Runs [_start]; a failure is logged and lets the next [start] retry.
  Future<void> _startSafely() async {
    try {
      await _start();
    } catch (error, stackTrace) {
      _log('Starting push', error, stackTrace);
      for (final subscription in _subscriptions) {
        await subscription.cancel();
      }
      _subscriptions.clear();
      _starting = null;
    }
  }

  Future<void> _start() async {
    final granted = await _guard('Requesting the permission', _isGranted);
    if (granted != true) {
      _starting = null;
      return;
    }
    if (!_notifierReady) {
      await _guard(
        'Creating the channels',
        () => _notifier.initialize(_channels),
      );
      _notifierReady = true;
    }
    _subscriptions.addAll([
      _messaging.tokenRefreshes.listen(_register),
      _messaging.foregroundMessages.listen(_show),
      _messaging.openedMessages.listen(_opened.add),
      _notifier.taps.listen(_opened.add),
    ]);
    final token = await _guard('Reading the token', _messaging.token);
    if (token != null) await _register(token);
  }

  /// Asks only when the user was never asked, so a refusal is final.
  Future<bool> _isGranted() async {
    final current = await _messaging.permission();
    final result = current == PushPermission.notDetermined
        ? await _messaging.requestPermission()
        : current;
    return result == PushPermission.granted;
  }

  /// Skips a token already sent, keeping under the server rate limit.
  Future<void> _register(PushToken token) async {
    if (token.value == _registeredToken) return;
    _registeredToken = token.value;
    final sent = await _guard('Registering the token', () async {
      await _registrar.register(token);
      return true;
    });
    if (sent != true && _registeredToken == token.value) {
      _registeredToken = null;
    }
  }

  Future<void> _show(PushMessage message) async {
    if (!message.isVisible) return;
    await _guard('Showing a foreground message', () => _notifier.show(message));
  }

  Future<T?> _guard<T>(String action, Future<T?> Function() run) async {
    try {
      return await run();
    } catch (error, stackTrace) {
      _log(action, error, stackTrace);
      return null;
    }
  }

  void _log(String action, Object error, StackTrace stackTrace) =>
      developer.log(
        '$action failed',
        name: 'dragon_push',
        level: 900,
        error: error,
        stackTrace: stackTrace,
      );
}
