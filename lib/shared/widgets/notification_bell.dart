import 'dart:async';

import 'package:flutter/material.dart';

import '../../features/notifications/data/notification_service.dart';
import '../../features/notifications/presentation/pages/notifications_page.dart';

class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell>
    with WidgetsBindingObserver {
  Timer? _timer;
  StreamSubscription<void>? _subscription;
  bool _pending = false;
  bool _foreground = true;
  int _unreadCount = 0;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _subscription = NotificationService.changes.listen((_) {
      unawaited(_refresh());
    });
    _refresh();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _refresh();
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  Future<void> _refresh() async {
    if (!mounted || !_foreground) return;
    if (_isLoading) {
      _pending = true;
      return;
    }
    _isLoading = true;

    try {
      final notifications = await NotificationService.load().timeout(
        const Duration(seconds: 15),
      );

      if (!mounted) return;

      setState(() {
        _unreadCount = notifications
            .where((item) => item['is_unread'] == true)
            .length;
      });
    } catch (_) {
      // The notification screen provides a retry action if loading fails.
    } finally {
      _isLoading = false;
      if (_pending && mounted) {
        _pending = false;
        unawaited(_refresh());
      }
    }
  }

  Future<void> _open() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const NotificationsPage()));

    if (!mounted) return;
    await _refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Notifications',
      onPressed: _open,
      icon: Badge(
        isLabelVisible: _unreadCount > 0,
        label: Text(_unreadCount > 99 ? '99+' : '$_unreadCount'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}
