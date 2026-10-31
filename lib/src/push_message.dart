import 'dart:convert';
import 'dart:developer' as developer;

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

  /// Reads back a message saved with [toPayload]; `null` when [payload] is
  /// missing or unreadable.
  static PushMessage? fromPayload(String? payload) {
    if (payload == null) return null;
    try {
      final json = jsonDecode(payload);
      if (json is! Map<String, dynamic>) return null;
      final data = json['data'];
      if (data is! Map<String, dynamic>) return null;
      final title = json['title'];
      final body = json['body'];
      return PushMessage.fromRemote(
        title: title is String ? title : null,
        body: body is String ? body : null,
        data: data,
      );
    } on FormatException catch (error, stackTrace) {
      developer.log(
        'Unreadable notification payload',
        name: 'dragon_push',
        level: 900,
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  /// Saves this message as a string, e.g. a local notification payload.
  String toPayload() =>
      jsonEncode({'title': title, 'body': body, 'data': data});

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
