import 'package:flutter/foundation.dart';

/// A push notification received from the server.
///
/// FCM sends every `data` value as a string, so [data] keeps only string
/// values; convert numbers and dates on the app side.
@immutable
class PushMessage {
  /// Creates a [PushMessage].
  const PushMessage({this.title, this.body, this.data = const {}});

  /// Creates a [PushMessage] from a raw payload, dropping every `data` value
  /// that is not a string.
  factory PushMessage.fromRemote({
    String? title,
    String? body,
    Map<String, dynamic>? data,
  }) => PushMessage(
    title: title,
    body: body,
    data: {
      for (final MapEntry(:key, :value) in (data ?? const {}).entries)
        if (value is String) key: value,
    },
  );

  /// Title shown by the system, `null` for a data-only message.
  final String? title;

  /// Body shown by the system, `null` for a data-only message.
  final String? body;

  /// Extra values sent by the server, e.g. `type` and ids.
  final Map<String, String> data;

  /// What the message is about (`data.type`), `null` when missing or empty.
  ///
  /// Apps must accept unknown types without failing.
  String? get type => _nonEmpty(data['type']);

  /// Android channel the server asked for (`data.channel`), if any.
  String? get channelId => _nonEmpty(data['channel']);

  /// Whether the message has something to show to the user.
  bool get isVisible => title != null || body != null;

  static String? _nonEmpty(String? value) =>
      value == null || value.isEmpty ? null : value;

  @override
  bool operator ==(Object other) =>
      other is PushMessage &&
      other.title == title &&
      other.body == body &&
      mapEquals(other.data, data);

  @override
  int get hashCode => Object.hash(
    title,
    body,
    Object.hashAllUnordered(data.entries.map((e) => (e.key, e.value))),
  );

  @override
  String toString() => 'PushMessage(type: $type, title: $title)';
}
