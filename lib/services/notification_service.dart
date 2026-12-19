import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';

/// Effective notification permission exposed to the UI.
enum NotificationPermissionState {
  granted,
  denied,
  deniedPermanently,
  notDetermined,
  unknown,
}

/// Owns FCM token registration, the local foreground notification channel and
/// permission state for the signed-in customer.
///
/// All plugin calls are guarded so a missing platform channel (for example in
/// unit tests) or a transient Firebase error never breaks app startup.
class NotificationService extends ChangeNotifier {
  NotificationService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
    FlutterLocalNotificationsPlugin? localNotifications,
  }) : _messaging = messaging ?? FirebaseMessaging.instance,
       _firestore = firestore ?? FirebaseFirestore.instance,
       _localNotifications =
           localNotifications ?? FlutterLocalNotificationsPlugin();

  static const String orderChannelId = 'grocery_orders';
  static const String orderChannelName = 'Order updates';
  static const String orderChannelDescription =
      'Rider assignments and delivery updates for your orders.';
  static const String _notificationIcon = 'ic_stat_notifications';

  static const AndroidNotificationChannel _orderChannel =
      AndroidNotificationChannel(
        orderChannelId,
        orderChannelName,
        description: orderChannelDescription,
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
      );

  static const AndroidNotificationDetails _orderNotificationDetails =
      AndroidNotificationDetails(
        orderChannelId,
        orderChannelName,
        channelDescription: orderChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: _notificationIcon,
        playSound: true,
        enableVibration: true,
      );

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;
  final FlutterLocalNotificationsPlugin _localNotifications;

  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;
  final StreamController<String> _orderOpenController =
      StreamController<String>.broadcast();

  bool _initialized = false;
  bool _localReady = false;

  NotificationPermissionState _permission = NotificationPermissionState.unknown;
  String? _activeUid;
  String? _registeredUid;
  String? _registeredToken;
  String? _pendingOrderId;

  /// Last known permission state. Listeners are notified when it changes.
  NotificationPermissionState get permission => _permission;

  /// The FCM token currently stored under the active customer, if any.
  String? get registeredToken => _registeredToken;

  /// True when permission is granted and a token was stored for this device.
  bool get hasRegisteredToken => _registeredToken != null;

  /// Fired when the user taps an order notification (foreground local
  /// notification or background/terminated FCM notification).
  Stream<String> get orderOpenRequests => _orderOpenController.stream;

  /// Consumes an order tap received before the app subscribed to the stream.
  String? takePendingOrderOpen() {
    final id = _pendingOrderId;
    _pendingOrderId = null;
    return id;
  }

  String get _platformName =>
      kIsWeb ? 'web' : defaultTargetPlatform.name.toLowerCase();

  /// Sets up local notifications, the foreground FCM listener and token
  /// refresh tracking. Safe to call more than once.
  Future<void> initialize() async {
    if (_initialized) {
      return;
    }
    _initialized = true;

    // flutter_local_notifications is only wired for native targets.
    if (!kIsWeb) {
      try {
        const settings = InitializationSettings(
          android: AndroidInitializationSettings(_notificationIcon),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
          macOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        );
        await _localNotifications.initialize(
          settings,
          onDidReceiveNotificationResponse: (response) {
            _handleNotificationTap(response.payload);
          },
        );
        await _localNotifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.createNotificationChannel(_orderChannel);
        _localReady = true;
      } catch (_) {
        _localReady = false;
      }
    }

    try {
      _foregroundSubscription = FirebaseMessaging.onMessage.listen(
        _handleForegroundMessage,
      );
      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
        _handleRemoteOpen,
      );
      _tokenRefreshSubscription =
          // The FID-based register API is opt-in and not enabled for this app;
          // FCM registration tokens are still the supported delivery target.
          // ignore: deprecated_member_use
          _messaging.onTokenRefresh.listen(_handleTokenRefresh);
      // Capture the tap that launched the app from a terminated state.
      // ignore: deprecated_member_use
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _handleRemoteOpen(initialMessage);
      }
    } catch (_) {
      // Plugin unavailable (for example in widget tests).
    }
  }

  void _handleRemoteOpen(RemoteMessage message) {
    _handleNotificationTap(message.data['orderId']?.toString());
  }

  void _handleNotificationTap(String? payload) {
    final orderId = payload?.trim();
    if (orderId == null || orderId.isEmpty) {
      return;
    }
    if (_orderOpenController.hasListener) {
      _orderOpenController.add(orderId);
    } else {
      _pendingOrderId = orderId;
    }
  }

  /// Reads the current OS notification permission state.
  Future<NotificationPermissionState> refreshPermissionState() async {
    final state = await _readPermissionState();
    _setPermission(state);
    return state;
  }

  /// Registers this device for the signed-in customer.
  ///
  /// When [askIfNeeded] is true and the OS has not been asked yet, the system
  /// permission prompt is shown. Permission is never requested more than once
  /// automatically because a denied state is left untouched here.
  Future<NotificationPermissionState> enableForCustomer(
    String uid, {
    bool askIfNeeded = true,
  }) async {
    await initialize();
    _activeUid = uid;
    var state = await _readPermissionState();
    if (askIfNeeded && state == NotificationPermissionState.notDetermined) {
      state = await _requestPermissionState();
    }
    _setPermission(state);

    if (state == NotificationPermissionState.granted) {
      await _registerToken(uid);
    } else if (state == NotificationPermissionState.denied ||
        state == NotificationPermissionState.deniedPermanently) {
      await _removeStoredToken(uid);
    }
    return state;
  }

  /// Explicitly asks for notification permission (used by the Profile button).
  Future<NotificationPermissionState> requestPermission(String uid) async {
    await initialize();
    _activeUid = uid;
    var state = await _readPermissionState();
    if (state != NotificationPermissionState.granted &&
        state != NotificationPermissionState.deniedPermanently) {
      state = await _requestPermissionState();
    }
    _setPermission(state);
    if (state == NotificationPermissionState.granted) {
      await _registerToken(uid);
    }
    return state;
  }

  /// Opens the OS app settings page so a customer can enable notifications
  /// after permanently denying the system permission prompt.
  Future<void> openSystemSettings() async {
    try {
      await Geolocator.openAppSettings();
    } catch (_) {
      // Settings could not be opened; the UI copy still explains the step.
    }
  }

  /// Removes this device's token document before the customer signs out so a
  /// different account on the same phone never receives their notifications.
  Future<void> unregisterCurrentDevice() async {
    final uid = _activeUid;
    final token = _registeredToken;
    _activeUid = null;
    _setRegistered(null, null);
    if (uid == null) {
      return;
    }
    var tokenToRemove = token;
    if (tokenToRemove == null) {
      try {
        // ignore: deprecated_member_use
        tokenToRemove = await _messaging.getToken();
      } catch (_) {
        tokenToRemove = null;
      }
    }
    if (tokenToRemove != null) {
      await _deleteDeviceDoc(uid, tokenToRemove);
    }
  }

  Future<NotificationPermissionState> _readPermissionState() async {
    try {
      final settings = await _messaging.getNotificationSettings();
      return _mapAuthorization(settings.authorizationStatus);
    } catch (_) {
      return NotificationPermissionState.unknown;
    }
  }

  Future<NotificationPermissionState> _requestPermissionState() async {
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      return _mapAuthorization(settings.authorizationStatus);
    } catch (_) {
      return NotificationPermissionState.unknown;
    }
  }

  NotificationPermissionState _mapAuthorization(AuthorizationStatus status) {
    switch (status) {
      case AuthorizationStatus.authorized:
      case AuthorizationStatus.provisional:
        return NotificationPermissionState.granted;
      case AuthorizationStatus.denied:
        // On Apple platforms a denied notification permission cannot be
        // requested again; Android's `denied` may still show a prompt.
        return defaultTargetPlatform == TargetPlatform.iOS ||
                defaultTargetPlatform == TargetPlatform.macOS
            ? NotificationPermissionState.deniedPermanently
            : NotificationPermissionState.denied;
      case AuthorizationStatus.deniedPermanently:
        return NotificationPermissionState.deniedPermanently;
      case AuthorizationStatus.notDetermined:
        return NotificationPermissionState.notDetermined;
    }
  }

  void _setPermission(NotificationPermissionState state) {
    if (_permission == state) {
      return;
    }
    _permission = state;
    notifyListeners();
  }

  Future<void> _registerToken(String uid) async {
    try {
      // ignore: deprecated_member_use
      final token = await _messaging.getToken();
      if (token == null || token.isEmpty) {
        return;
      }
      final previousUid = _registeredUid;
      final previousToken = _registeredToken;
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('devices')
          .doc(token)
          .set({
            'token': token,
            'platform': _platformName,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
      _setRegistered(uid, token);
      if (previousToken != null &&
          previousUid != null &&
          (previousUid != uid || previousToken != token)) {
        await _deleteDeviceDoc(previousUid, previousToken);
      }
    } catch (error) {
      // Registration will be retried on the next resume/permission refresh.
      debugPrint('NotificationService: failed to register token: $error');
    }
  }

  void _setRegistered(String? uid, String? token) {
    final changed = _registeredUid != uid || _registeredToken != token;
    _registeredUid = uid;
    _registeredToken = token;
    if (changed) {
      notifyListeners();
    }
  }

  Future<void> _removeStoredToken(String uid) async {
    try {
      // ignore: deprecated_member_use
      final token = _registeredToken ?? await _messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _deleteDeviceDoc(uid, token);
      }
    } catch (_) {
      // Best effort cleanup only.
    }
    if (_registeredUid == uid) {
      _setRegistered(null, null);
    }
  }

  Future<void> _deleteDeviceDoc(String uid, String token) async {
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('devices')
          .doc(token)
          .delete();
    } catch (_) {
      // Best effort cleanup only.
    }
  }

  void _handleTokenRefresh(String token) {
    final uid = _activeUid;
    if (uid == null || token.isEmpty) {
      return;
    }
    unawaited(_storeRefreshedToken(uid, token));
  }

  Future<void> _storeRefreshedToken(String uid, String token) async {
    if (_permission != NotificationPermissionState.granted) {
      return;
    }
    final previousUid = _registeredUid;
    final previousToken = _registeredToken;
    try {
      await _firestore
          .collection('users')
          .doc(uid)
          .collection('devices')
          .doc(token)
          .set({
            'token': token,
            'platform': _platformName,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
      _setRegistered(uid, token);
      if (previousToken != null &&
          previousUid != null &&
          (previousUid != uid || previousToken != token)) {
        await _deleteDeviceDoc(previousUid, previousToken);
      }
    } catch (error) {
      // Next app resume will retry registration.
      debugPrint('NotificationService: failed to save refreshed token: $error');
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    if (kIsWeb || !_localReady) {
      return;
    }
    final notification = message.notification;
    final title =
        notification?.title ?? message.data['title']?.toString() ?? '';
    final body = notification?.body ?? message.data['body']?.toString() ?? '';
    if (title.trim().isEmpty && body.trim().isEmpty) {
      return;
    }
    final payload = message.data['orderId']?.toString();
    try {
      await _localNotifications.show(
        DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
        title.trim().isEmpty ? 'Grocery Store' : title.trim(),
        body.trim(),
        const NotificationDetails(android: _orderNotificationDetails),
        payload: payload,
      );
    } catch (_) {
      // Foreground display is best effort; the in-app order screen still refreshes.
    }
  }

  @override
  void dispose() {
    _foregroundSubscription?.cancel();
    _openedSubscription?.cancel();
    _tokenRefreshSubscription?.cancel();
    _orderOpenController.close();
    super.dispose();
  }
}
