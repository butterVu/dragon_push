import 'dart:async';

import 'package:dragon_push/dragon_push.dart';
import 'package:flutter_test/flutter_test.dart';

const _token = PushToken(value: 'token-1', platform: PushPlatform.android);

class _FakeMessagingClient implements PushMessagingClient {
  PushPermission currentPermission = PushPermission.granted;
  PushPermission answer = PushPermission.granted;
  PushToken? currentToken = _token;
  PushMessage? launch;
  int permissionRequests = 0;
  int deletedTokens = 0;

  final tokenRefreshController = StreamController<PushToken>.broadcast();
  final foregroundController = StreamController<PushMessage>.broadcast();
  final openedController = StreamController<PushMessage>.broadcast();

  @override
  Future<PushPermission> permission() async => currentPermission;

  @override
  Future<PushPermission> requestPermission() async {
    permissionRequests++;
    return currentPermission = answer;
  }

  @override
  Future<PushToken?> token() async => currentToken;

  /// Makes the streams throw, like Firebase when it did not start.
  bool failing = false;

  @override
  Stream<PushToken> get tokenRefreshes => failing
      ? throw StateError('Firebase is not initialized')
      : tokenRefreshController.stream;

  @override
  Future<void> deleteToken() async => deletedTokens++;

  @override
  Stream<PushMessage> get foregroundMessages => foregroundController.stream;

  @override
  Stream<PushMessage> get openedMessages => openedController.stream;

  @override
  Future<PushMessage?> initialMessage() async => launch;
}

class _FakeLocalNotifier implements LocalNotifier {
  final initializedWith = <List<PushChannel>>[];
  final shown = <PushMessage>[];
  final tapController = StreamController<PushMessage>.broadcast();
  PushMessage? launch;

  @override
  Future<void> initialize(List<PushChannel> channels) async =>
      initializedWith.add(channels);

  @override
  Future<void> show(PushMessage message) async => shown.add(message);

  @override
  Stream<PushMessage> get taps => tapController.stream;

  @override
  Future<PushMessage?> launchMessage() async => launch;
}

class _FakeRegistrar implements PushTokenRegistrar {
  final registered = <PushToken>[];
  int unregistered = 0;
  Object? registerError;
  Object? unregisterError;

  @override
  Future<void> register(PushToken token) async {
    registered.add(token);
    if (registerError case final error?) throw error;
  }

  @override
  Future<void> unregister() async {
    unregistered++;
    if (unregisterError case final error?) throw error;
  }
}

void main() {
  late _FakeMessagingClient messaging;
  late _FakeLocalNotifier notifier;
  late _FakeRegistrar registrar;
  late DefaultPushService service;
  final channels = [PushChannels.orders('Đơn hàng')];

  setUp(() {
    messaging = _FakeMessagingClient();
    notifier = _FakeLocalNotifier();
    registrar = _FakeRegistrar();
    service = DefaultPushService(
      messaging: messaging,
      notifier: notifier,
      registrar: registrar,
      channels: channels,
    );
  });

  group('start', () {
    test('registers the token and creates the channels when granted', () async {
      await service.start();

      expect(registrar.registered, [_token]);
      expect(notifier.initializedWith, [channels]);
    });

    test('asks once when never asked, then registers', () async {
      messaging.currentPermission = PushPermission.notDetermined;

      await service.start();

      expect(messaging.permissionRequests, 1);
      expect(registrar.registered, [_token]);
    });

    test('does not register when the user refuses', () async {
      messaging
        ..currentPermission = PushPermission.notDetermined
        ..answer = PushPermission.denied;

      await service.start();

      expect(registrar.registered, isEmpty);
      expect(notifier.initializedWith, isEmpty);
    });

    test('never asks again after a refusal', () async {
      messaging.currentPermission = PushPermission.denied;

      await service.start();
      await service.start();

      expect(messaging.permissionRequests, 0);
      expect(registrar.registered, isEmpty);
    });

    test('a second start adds no listener and no request', () async {
      await service.start();
      await service.start();
      messaging.foregroundController.add(const PushMessage(title: 'A'));
      await pumpEventQueue();

      expect(registrar.registered, [_token]);
      expect(notifier.shown, hasLength(1));
    });

    test('registers again when FCM issues a new token', () async {
      await service.start();
      const refreshed = PushToken(value: 'token-2', platform: PushPlatform.ios);
      messaging.tokenRefreshController.add(refreshed);
      await pumpEventQueue();

      expect(registrar.registered, [_token, refreshed]);
    });

    test('retries the same token after a failed registration', () async {
      registrar.registerError = Exception('network');
      await service.start();
      registrar.registerError = null;
      messaging.tokenRefreshController.add(_token);
      await pumpEventQueue();

      expect(registrar.registered, [_token, _token]);
    });

    test('never throws when the registrar fails', () async {
      registrar.registerError = Exception('network');

      await expectLater(service.start(), completes);
    });

    test('never throws and retries when the platform fails', () async {
      messaging.failing = true;

      await expectLater(service.start(), completes);
      messaging.failing = false;
      await service.start();

      expect(registrar.registered, [_token]);
    });

    test('skips registration when FCM has no token', () async {
      messaging.currentToken = null;

      await service.start();

      expect(registrar.registered, isEmpty);
    });
  });

  group('foreground messages', () {
    test('are shown as local notifications', () async {
      await service.start();
      const message = PushMessage(title: 'Nạp tiền', data: {'type': 'x'});
      messaging.foregroundController.add(message);
      await pumpEventQueue();

      expect(notifier.shown, [message]);
    });

    test('without title and body are not shown', () async {
      await service.start();
      messaging.foregroundController.add(
        const PushMessage(data: {'type': 'x'}),
      );
      await pumpEventQueue();

      expect(notifier.shown, isEmpty);
    });
  });

  group('opened', () {
    test('emits FCM and local taps, unknown types included', () async {
      final opened = <PushMessage>[];
      service.opened.listen(opened.add);
      await service.start();
      const fromFcm = PushMessage(data: {'type': 'unknown_type'});
      const fromLocal = PushMessage(title: 'A');
      messaging.openedController.add(fromFcm);
      notifier.tapController.add(fromLocal);
      await pumpEventQueue();

      expect(opened, [fromFcm, fromLocal]);
    });
  });

  group('takeInitialMessage', () {
    test('returns the launch message only once', () async {
      const message = PushMessage(data: {'type': 'test'});
      messaging.launch = message;

      expect(await service.takeInitialMessage(), message);
      expect(await service.takeInitialMessage(), isNull);
    });

    test(
      'falls back to the local notification that launched the app',
      () async {
        const message = PushMessage(title: 'A');
        notifier.launch = message;

        expect(await service.takeInitialMessage(), message);
      },
    );
  });

  group('stop', () {
    test('unregisters, deletes the token and stops listening', () async {
      await service.start();
      await service.stop();
      messaging.foregroundController.add(const PushMessage(title: 'A'));
      await pumpEventQueue();

      expect(registrar.unregistered, 1);
      expect(messaging.deletedTokens, 1);
      expect(notifier.shown, isEmpty);
    });

    test('deletes the token even when unregistering fails', () async {
      registrar.unregisterError = Exception('network');

      await service.stop();

      expect(messaging.deletedTokens, 1);
    });

    test('lets the next start register the same token again', () async {
      await service.start();
      await service.stop();
      await service.start();

      expect(registrar.registered, [_token, _token]);
    });
  });
}
