import 'package:flutter/foundation.dart';

/// How strongly an Android channel interrupts the user.
enum PushImportance {
  /// Shown silently in the notification drawer.
  low,

  /// Makes a sound, the Android default.
  normal,

  /// Makes a sound and pops up on screen.
  high,
}

/// An Android notification channel; ignored on iOS.
@immutable
class PushChannel {
  /// Creates a [PushChannel].
  const PushChannel({
    required this.id,
    required this.name,
    this.importance = PushImportance.normal,
  });

  /// Id the server sends in `data.channel` and `android.channelId`.
  final String id;

  /// Name shown in the system settings, already translated.
  final String name;

  /// How strongly the channel interrupts the user.
  final PushImportance importance;
}

/// Channels agreed with the backend (`push-notifications-api.md` 5.2).
///
/// Each app picks the channels it needs and passes their translated name.
abstract final class PushChannels {
  /// Order status updates of the customer.
  static PushChannel orders(String name) =>
      PushChannel(id: 'orders', name: name);

  /// Wallet top-ups and withdrawals.
  static PushChannel wallet(String name) =>
      PushChannel(id: 'wallet', name: name);

  /// Account and profile changes.
  static PushChannel account(String name) =>
      PushChannel(id: 'account', name: name, importance: PushImportance.low);

  /// Order offers for drivers, the driver app only.
  static PushChannel driverOffers(String name) => PushChannel(
    id: 'driver_offers',
    name: name,
    importance: PushImportance.high,
  );
}
