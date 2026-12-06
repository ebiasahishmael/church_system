import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../firebase_options.dart';
import '../../features/notifications/presentation/pages/notifications_page.dart';

bool get supportsAndroidPush =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

@pragma('vm:entry-point')
Future<void> androidPushBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Android displays notification payloads itself. No Supabase login or UI work
  // takes place in this isolate, and data-only messages do not display alerts.
}

class AndroidPushReceiver extends StatefulWidget {
  const AndroidPushReceiver({super.key, required this.child});
  final Widget child;
  @override
  State<AndroidPushReceiver> createState() => _AndroidPushReceiverState();
}

class _AndroidPushReceiverState extends State<AndroidPushReceiver>
    with WidgetsBindingObserver {
  StreamSubscription<AuthState>? _auth;
  StreamSubscription<RemoteMessage>? _foreground;
  StreamSubscription<RemoteMessage>? _opened;
  StreamSubscription<String>? _registered;
  String? _registrationId;
  bool _permissionRequested = false;
  bool _ready = false;
  bool _disposed = false;
  bool _pendingOpen = false;
  bool _navigating = false;
  Future<void> _work = Future.value();

  @override
  void initState() {
    super.initState();
    if (!supportsAndroidPush) return;
    WidgetsBinding.instance.addObserver(this);
    // This widget is created only after Supabase initialisation succeeds.
    _auth = Supabase.instance.client.auth.onAuthStateChange.listen(
      (_) => _queueSync(),
    );
    unawaited(_initialise());
  }

  Future<void> _initialise() async {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      if (_disposed) return;
      FirebaseMessaging.onBackgroundMessage(androidPushBackgroundHandler);
      _foreground = FirebaseMessaging.onMessage.listen((message) {
        if (!mounted || Supabase.instance.client.auth.currentUser == null) {
          return;
        }
        // Resolve content through the authenticated notification list rather
        // than treating externally supplied payload text/URLs as trusted UI.
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('A new church update is available.'),
            action: SnackBarAction(
              label: 'View',
              onPressed: _openNotifications,
            ),
          ),
        );
      });
      _opened = FirebaseMessaging.onMessageOpenedApp.listen(
        (_) => _openNotifications(),
      );
      // Version 17 uses registration events (Firebase Installation IDs).
      _registered = FirebaseMessaging.instance.onRegistered.listen((id) {
        _registrationId = id;
        unawaited(_saveRegistration(id));
      });
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (_disposed) return;
      _ready = true;
      if (initial != null) _pendingOpen = true;
      _queueSync();
    } catch (_) {
      debugPrint(
        'Android push setup unavailable. In-app notifications remain available.',
      );
    }
  }

  Future<void> _saveRegistration(String id) async {
    final session = Supabase.instance.client.auth.currentSession;
    if (_disposed || session == null) return;
    try {
      await Supabase.instance.client
          .rpc(
            'register_push_device',
            params: {
              'p_registration_id': id,
              'p_expected_member_id': session.user.id,
            },
          )
          .timeout(const Duration(seconds: 15));
      if (!_disposed &&
          Supabase.instance.client.auth.currentUser?.id == session.user.id) {
        debugPrint('Android device registered for church notifications.');
      }
    } catch (_) {
      debugPrint(
        'Device registration pending. It will retry when the app resumes or signs in.',
      );
    }
  }

  void _queueSync() {
    _work = _work.then((_) => _sync()).catchError((Object _) {
      debugPrint('Android push registration could not be completed.');
    });
  }

  Future<void> _sync() async {
    if (_disposed || !_ready) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      // This device must not retain direct-send registration after logout.
      await FirebaseMessaging.instance.unregister();
      return;
    }
    var settings = await FirebaseMessaging.instance.getNotificationSettings();
    if (!_permissionRequested) {
      _permissionRequested = true;
      settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
    }
    if (_disposed || Supabase.instance.client.auth.currentUser?.id != user.id) {
      return;
    }
    if (settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional) {
      await FirebaseMessaging.instance.register();
    } else {
      final id = _registrationId;
      if (id != null) {
        await Supabase.instance.client
            .rpc(
              'unregister_push_device',
              params: {
                'p_registration_id': id,
                'p_expected_member_id': user.id,
              },
            )
            .timeout(const Duration(seconds: 15));
      }
      await FirebaseMessaging.instance.unregister();
    }
    if (_pendingOpen && mounted) _openNotifications();
  }

  void _openNotifications() {
    if (!mounted || _navigating) return;
    if (Supabase.instance.client.auth.currentSession == null) {
      _pendingOpen = true;
      return;
    }
    _pendingOpen = false;
    _navigating = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _navigating = false;
        return;
      }
      try {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const NotificationsPage()),
        );
      } finally {
        _navigating = false;
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _ready) _queueSync();
  }

  @override
  void dispose() {
    _disposed = true;
    if (supportsAndroidPush) WidgetsBinding.instance.removeObserver(this);
    _auth?.cancel();
    _foreground?.cancel();
    _opened?.cancel();
    _registered?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
