# dragon_push

Push notifications (Firebase Cloud Messaging) shared by the Dragon apps
(rocket, gozon, rocketio_driver).

The package asks for the permission, gets the FCM token, sends it to your
server, refreshes it, shows notifications while the app is in the foreground,
creates the Android channels and reports taps. Your app only says **how to
call its API** and **which screen to open**.

Backend contract: `gozon-backend/docs/push-notifications-api.md`.

## Use it in 3 steps

```dart
// 1. Once, after Firebase.initializeApp.
final push = DragonPush.create(
  registrar: MyPushTokenRegistrar(api),
  channels: [
    PushChannels.orders('Đơn hàng'),
    PushChannels.wallet('Ví'),
  ],
);

// 2. On the home screen, after sign-in and on every launch while signed in.
push.opened.listen(openScreenFor); // listen first so no tap is missed
await push.start();
final launch = await push.takeInitialMessage();
if (launch != null) openScreenFor(launch);

// 3. Before sign-out.
await push.stop();
```

`start` and `stop` never throw: failures are logged under `dragon_push`.
A user who refuses the permission is never asked again, and the app keeps
working without push.

### The registrar

```dart
class MyPushTokenRegistrar implements PushTokenRegistrar {
  @override
  Future<void> register(PushToken token) => api.put(
    '/devices/me/push-token',
    {'deviceId': deviceId, 'token': token.value, 'platform': token.platform.name},
  );

  @override
  Future<void> unregister() =>
      api.delete('/devices/me/push-token', query: {'deviceId': deviceId});
}
```

### Opening a screen

Read `message.type` (`data.type`). Every `data` value is a string. Unknown or
missing types must open the home screen without failing.

## Platform setup (each app)

Android:

- `lib/firebase_options.dart` and `android/app/google-services.json` from
  `flutterfire configure`, and `Firebase.initializeApp` in `main()`.
- `minSdk` 24 or more, `compileSdk` 35 or more.
- Core library desugaring in `android/app/build.gradle.kts`, required by
  `flutter_local_notifications`:

  ```kotlin
  android {
      compileOptions { isCoreLibraryDesugaringEnabled = true }
  }
  dependencies {
      coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
  }
  ```

- In `AndroidManifest.xml`: the `android.permission.POST_NOTIFICATIONS`
  permission, and a default channel matching one passed to `create`:

  ```xml
  <meta-data
      android:name="com.google.firebase.messaging.default_notification_channel_id"
      android:value="orders" />
  ```

iOS (by hand):

- Xcode: Push Notifications capability, and Background Modes with Remote
  notifications.
- Upload the APNs key (`.p8`) in the Firebase Console.
- `ios/Runner/GoogleService-Info.plist`.

## Notes

- No background message handler is registered: the server always sends a
  `notification`, which the system shows by itself.
- The FCM registration token (`getToken`) is used on purpose although
  `firebase_messaging` 17 deprecates it; see `FirebasePushMessagingClient`.
- `FirebasePushMessagingClient` and `FlutterLocalNotifier` only wrap plugins
  and have no unit tests; the logic lives in `DefaultPushService`, tested with
  fakes in `test/`. Run `flutter test` in this folder.
