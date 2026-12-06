import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import 'giving_transfer_flyer.dart';
import 'transfer_account_card.dart';

class TransferDetailsTab extends StatefulWidget {
  const TransferDetailsTab({
    super.key,
    required this.accountsFuture,
    required this.padding,
    required this.onRetry,
  });
  final Future<List<Map<String, dynamic>>> accountsFuture;
  final EdgeInsets padding;
  final VoidCallback onRetry;

  @override
  State<TransferDetailsTab> createState() => _TransferDetailsTabState();
}

class _TransferDetailsTabState extends State<TransferDetailsTab>
    with WidgetsBindingObserver {
  TabController? _tabs;
  Timer? _timer;
  int _lastTabIndex = -1;
  int _futureVersion = 0;
  bool _bound = false;
  bool _busy = true;
  bool _foreground = true;
  bool _refreshFailed = false;

  bool get _active => _tabs == null || _tabs!.index == 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _watch(widget.accountsFuture);
  }

  void _watch(Future<List<Map<String, dynamic>>> future) {
    final version = ++_futureVersion;
    _busy = true;
    _refreshFailed = false;
    // FutureBuilder renders the result; this flag only prevents overlapping loads.
    future.then<void>(
      (_) {
        if (mounted && version == _futureVersion) _busy = false;
      },
      onError: (Object error, StackTrace stack) {
        if (mounted && version == _futureVersion) _busy = false;
      },
    );
  }

  @override
  void didUpdateWidget(covariant TransferDetailsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.accountsFuture, oldWidget.accountsFuture)) {
      _watch(widget.accountsFuture);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tabs = DefaultTabController.maybeOf(context);
    if (!_bound || !identical(tabs, _tabs)) {
      _tabs?.removeListener(_onTabChanged);
      _bound = true;
      _tabs = tabs;
      _lastTabIndex = tabs?.index ?? 1;
      _tabs?.addListener(_onTabChanged);
      _startTimer();
      // The initial Future may have been loaded before this tab was opened.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _active) _refresh();
      });
    }
  }

  void _onTabChanged() {
    final index = _tabs?.index ?? 1;
    if (index == _lastTabIndex) return;
    _lastTabIndex = index;
    if (index == 1) _refresh();
  }

  void _startTimer() {
    _timer?.cancel();
    if (!_foreground) return;
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted && _foreground && _active) _refresh();
    });
  }

  void _refresh() {
    if (!mounted || _busy || !_foreground) return;
    _busy = true;
    try {
      // Existing GivingPage callback replaces accountsFuture with a fresh load.
      widget.onRetry();
    } catch (_) {
      _busy = false;
      setState(() => _refreshFailed = true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _startTimer();
      if (_active) _refresh();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabs?.removeListener(_onTabChanged);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: widget.padding,
    children: [
      const Text(
        'Transfer directly',
        style: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.6,
          color: AppColors.darkText,
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'Use the payment details below for your branch. Direct transfers require confirmation by the church.',
        style: TextStyle(color: AppColors.mutedText, height: 1.5),
      ),
      const SizedBox(height: 20),
      GivingTransferFlyer(refreshSignal: widget.accountsFuture),
      const SizedBox(height: 24),
      const Text(
        'Payment details',
        style: TextStyle(
          color: AppColors.darkText,
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'Copy the account number using the button beside it. Details refresh automatically.',
        style: TextStyle(color: AppColors.mutedText, fontSize: 12, height: 1.5),
      ),
      const SizedBox(height: 16),
      FutureBuilder<List<Map<String, dynamic>>>(
        future: widget.accountsFuture,
        builder: (context, snapshot) {
          final updating = snapshot.connectionState != ConnectionState.done;
          if (updating && !snapshot.hasData) {
            return const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError || _refreshFailed) {
            return TextButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Could not load transfer details. Retry'),
            );
          }
          final accounts = snapshot.data ?? [];
          if (accounts.isEmpty && updating) {
            return const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (accounts.isEmpty) {
            return Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE4EDF2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'No payment details are available. Select your branch in your profile, or contact the church.',
                    style: TextStyle(color: AppColors.mutedText, height: 1.5),
                  ),
                  TextButton(
                    onPressed: _refresh,
                    child: const Text('Reload details'),
                  ),
                ],
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (updating)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(),
                ),
              ...accounts.map(
                (account) => TransferAccountCard(
                  account: account,
                  copyEnabled: !updating,
                ),
              ),
            ],
          );
        },
      ),
    ],
  );
}
