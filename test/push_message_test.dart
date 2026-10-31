import 'package:dragon_push/dragon_push.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PushMessage.fromRemote', () {
    test('keeps string values and drops the others', () {
      final message = PushMessage.fromRemote(
        title: 'Nạp tiền',
        data: {'type': 'wallet_topup', 'amount': 5000, 'id': 'a1', 'x': null},
      );

      expect(message.data, {'type': 'wallet_topup', 'id': 'a1'});
      expect(message.type, 'wallet_topup');
    });

    test('accepts a missing data map', () {
      final message = PushMessage.fromRemote(title: 'Thử');

      expect(message.data, isEmpty);
      expect(message.type, isNull);
    });
  });

  group('payload', () {
    test('round-trips title, body and data', () {
      const message = PushMessage(
        title: 'Nạp tiền',
        body: 'Thành công',
        data: {'type': 'wallet_topup', 'topupOrderId': 'a1'},
      );

      expect(PushMessage.fromPayload(message.toPayload()), message);
    });

    test('returns null for a missing or unreadable payload', () {
      expect(PushMessage.fromPayload(null), isNull);
      expect(PushMessage.fromPayload('not json'), isNull);
      expect(PushMessage.fromPayload('[1, 2]'), isNull);
      expect(PushMessage.fromPayload('{"title": "A"}'), isNull);
    });

    test('ignores a title that is not a string', () {
      final message = PushMessage.fromPayload('{"title": 1, "data": {}}');

      expect(message, const PushMessage());
    });
  });

  test('type and channelId are null when empty', () {
    const message = PushMessage(data: {'type': '', 'channel': ''});

    expect(message.type, isNull);
    expect(message.channelId, isNull);
  });

  test('isVisible needs a title or a body', () {
    expect(const PushMessage(data: {'type': 'test'}).isVisible, isFalse);
    expect(const PushMessage(body: 'Xin chào').isVisible, isTrue);
  });

  test('equal messages are equal whatever the data order', () {
    const first = PushMessage(title: 'A', data: {'a': '1', 'b': '2'});
    const second = PushMessage(title: 'A', data: {'b': '2', 'a': '1'});

    expect(first, second);
    expect(first.hashCode, second.hashCode);
  });
}
