import 'dart:async';

import 'package:flutter/material.dart';

/// Loads once, refreshes in the background, and retains the last good result.
/// It runs only while mounted and while the app is resumed.
class DashboardAutoRefresh<T> extends StatefulWidget {
  const DashboardAutoRefresh({
    super.key,
    required this.load,
    required this.builder,
  });

  final Future<T> Function() load;
  final Widget Function(BuildContext context, AsyncSnapshot<T> snapshot)
  builder;

  @override
  State<DashboardAutoRefresh<T>> createState() =>
      _DashboardAutoRefreshState<T>();
}

class _DashboardAutoRefreshState<T> extends State<DashboardAutoRefresh<T>>
    with WidgetsBindingObserver {
  AsyncSnapshot<T> _snapshot = AsyncSnapshot<T>.waiting();
  Timer? _timer;
  bool _active = false;
  bool _fetching = false;
  bool _stale = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    final state = WidgetsBinding.instance.lifecycleState;
    _active = state == null || state == AppLifecycleState.resumed;

    if (_active) {
      _refresh();
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _refresh());
  }

  Future<void> _refresh() async {
    if (!mounted || !_active || _fetching) return;
    _fetching = true;

    try {
      final data = await widget.load();
      if (!mounted) return;

      setState(() {
        _snapshot = AsyncSnapshot<T>.withData(ConnectionState.done, data);
        _stale = false;
      });
    } catch (error, stackTrace) {
      if (!mounted) return;

      setState(() {
        if (_snapshot.hasData) {
          // Keep the previous successful data visible after a failed refresh.
          _stale = true;
        } else {
          _snapshot = AsyncSnapshot<T>.withError(
            ConnectionState.done,
            error,
            stackTrace,
          );
        }
      });
    } finally {
      _fetching = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;

    if (_active) {
      _refresh();
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_stale) return widget.builder(context, _snapshot);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.builder(context, _snapshot),
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Text(
            'Showing the last successful update. Retrying automatically.',
            style: TextStyle(
              color: Color(0xFF947020),
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
