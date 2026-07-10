import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'masked_client.dart';
import 'spur_store.dart';

// ============================================================
// ALARM RELAY — Firebase Messaging + local notification display
// ============================================================
// Cold-start taps (app was killed) stash the link so the shell picks it
// up on the next boot.  Warm taps (background / foreground) deliver the
// link live via [onLink] without persisting it — push links are one-time.
//
// Channel id / name MUST match the meta-data declared in
// android/app/src/main/AndroidManifest.xml.  The small icon references
// res/drawable/ic_notification.xml — a dedicated monochrome flame that
// is intentionally NOT the launcher art.
// ============================================================

const String kBeaconChannelId = 'roost_beacon_v1';
const String kBeaconChannelName = 'Rooster Updates';
const String _smallIcon = '@drawable/ic_notification';

@pragma('vm:entry-point')
Future<void> _bgHandler(RemoteMessage message) async {
  // OS renders the notification; tap is processed on resume / boot.
}

class AlarmRelay {
  AlarmRelay(this._store);

  final SpurStore _store;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  FirebaseMessaging? _fm;
  String? _token;
  bool _ready = false;

  /// Live push link delivery → loaded straight into the WebView.
  void Function(String link)? onLink;

  /// Fired when FCM rotates the token → re-post to the gate.
  void Function(String token)? onTokenRotated;

  String? get token => _token;

  Future<void> boot() async {
    if (_ready) return;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
        if (kDebugMode) debugPrint('[AlarmRelay] Firebase re-initialized');
      }
      _fm = FirebaseMessaging.instance;
      FirebaseMessaging.onBackgroundMessage(_bgHandler);

      await _setupLocal();

      _token = await _fm!.getToken();
      if (kDebugMode) {
        if (_token != null && _token!.isNotEmpty) {
          debugPrint('[AlarmRelay] FCM token acquired '
              '(len=${_token!.length}, first16=${_token!.substring(0, 16)}…)');
          debugPrint('[AlarmRelay] full token: $_token');
        } else {
          debugPrint('[AlarmRelay] getToken() returned null/empty — '
              'check google-services.json and that Play Services is on the device');
        }
      }
      _fm!.onTokenRefresh.listen((String t) {
        if (kDebugMode) debugPrint('[AlarmRelay] token rotated: $t');
        _token = t;
        onTokenRotated?.call(t);
      });

      FirebaseMessaging.onMessage.listen((RemoteMessage m) {
        if (kDebugMode) {
          debugPrint('[AlarmRelay] onMessage (foreground): '
              'title=${m.notification?.title} '
              'body=${m.notification?.body} '
              'data=${m.data}');
        }
        _onForeground(m);
      });
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage m) {
        if (kDebugMode) debugPrint('[AlarmRelay] warm tap: data=${m.data}');
        _onWarmTap(m);
      });

      final RemoteMessage? initial = await _fm!.getInitialMessage();
      if (initial != null) {
        if (kDebugMode) debugPrint('[AlarmRelay] cold tap: data=${initial.data}');
        _onColdTap(initial);
      }

      _ready = true;
    } catch (e, st) {
      if (kDebugMode) {
        debugPrint('[AlarmRelay] boot failed: $e\n$st');
      }
    }
  }

  Future<void> _setupLocal() async {
    const AndroidInitializationSettings android =
        AndroidInitializationSettings(_smallIcon);
    const DarwinInitializationSettings ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _local.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (NotificationResponse r) {
        final String? payload = r.payload;
        if (payload == null || payload.isEmpty) return;
        try {
          final Map<String, dynamic> data =
              jsonDecode(payload) as Map<String, dynamic>;
          final String? link = data['url'] as String?;
          if (link != null && link.isNotEmpty) onLink?.call(link);
        } catch (_) {}
      },
    );

    if (Platform.isAndroid) {
      final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
          _local.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          kBeaconChannelId,
          kBeaconChannelName,
          description: 'Rooster Sprint updates and offers',
          importance: Importance.high,
        ),
      );
    }
  }

  /// Asks for notification permission (Android 13+ dialog).  Records an
  /// OS-denied flag so the invite promo never loops.
  Future<bool> askPermission() async {
    if (_fm == null) {
      if (kDebugMode) {
        debugPrint('[AlarmRelay] askPermission skipped — FCM not initialized');
      }
      return false;
    }
    final NotificationSettings settings = await _fm!.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final AuthorizationStatus status = settings.authorizationStatus;
    final bool granted = status == AuthorizationStatus.authorized ||
        status == AuthorizationStatus.provisional;
    if (kDebugMode) {
      debugPrint('[AlarmRelay] permission status=$status granted=$granted');
    }

    await _store.markPushAllowed(granted);
    if (status == AuthorizationStatus.denied) {
      await _store.markPushBlockedByOs();
    }
    return granted;
  }

  void _onForeground(RemoteMessage message) async {
    final RemoteNotification? n = message.notification;
    if (n == null || !Platform.isAndroid) return;

    AndroidNotificationDetails? details;
    final String? imageUrl = n.android?.imageUrl;
    if (imageUrl != null && imageUrl.isNotEmpty) {
      final Uint8List? bytes = await _fetchImage(imageUrl);
      if (bytes != null) {
        details = AndroidNotificationDetails(
          kBeaconChannelId,
          kBeaconChannelName,
          importance: Importance.high,
          priority: Priority.high,
          icon: _smallIcon,
          styleInformation: BigPictureStyleInformation(
            ByteArrayAndroidBitmap(bytes),
            largeIcon: const DrawableResourceAndroidBitmap(
              '@mipmap/ic_launcher',
            ),
          ),
        );
      }
    }

    details ??= const AndroidNotificationDetails(
      kBeaconChannelId,
      kBeaconChannelName,
      importance: Importance.high,
      priority: Priority.high,
      icon: _smallIcon,
    );

    await _local.show(
      n.hashCode,
      n.title,
      n.body,
      NotificationDetails(android: details),
      payload: message.data.isNotEmpty ? jsonEncode(message.data) : null,
    );
  }

  void _onColdTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      _store.stashPendingLink(link);
    }
  }

  void _onWarmTap(RemoteMessage message) {
    final String? link = message.data['url'] as String?;
    if (link != null && link.isNotEmpty) {
      onLink?.call(link);
    }
  }

  Future<Uint8List?> _fetchImage(String url) async {
    try {
      final dynamic res = await roosterNet
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return res.bodyBytes as Uint8List;
    } catch (_) {}
    return null;
  }
}
