import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/giving_service.dart';
import 'dart:async';
import '../../../../shared/widgets/member_page_background.dart';
import '../../../../shared/widgets/member_form_section.dart';

class GivingPage extends StatefulWidget {
  const GivingPage({super.key});

  @override
  State<GivingPage> createState() => _GivingPageState();
}

class _GivingPageState extends State<GivingPage> with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();

  late Future<List<Map<String, dynamic>>> _accountsFuture;
  late Future<List<Map<String, dynamic>>> _historyFuture;

  String _category = 'offering';
  String? _requestId;
  String? _reference;
  String? _checkoutUrl;
  bool _busy = false;
  Timer? _paymentTimer;
  int _automaticChecks = 0;

  static const _categories = {
    'tithe': 'Tithe',
    'offering': 'Offering',
    'thanksgiving': 'Thanksgiving',
    'special_contribution': 'Special contribution',
  };
  Widget _statusBadges(String status, bool test) {
    final color = switch (status) {
      'confirmed' => const Color(0xFF247C50),
      'pending' => const Color(0xFF94701E),
      'failed' => AppColors.crossRed,
      'reversed' => const Color(0xFF8655A8),
      _ => AppColors.mutedText,
    };

    final label = status.isEmpty
        ? 'Unknown'
        : '${status[0].toUpperCase()}${status.substring(1)}';

    Widget badge(String text, Color badgeColor) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: badgeColor.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: badgeColor,
          ),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        badge(label, color),
        if (test) badge('Test', AppColors.mutedText),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _accountsFuture = GivingService.loadTransferAccounts();
    _historyFuture = GivingService.loadHistory();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _paymentTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  int? _parseAmount(String value) {
    final text = value.trim();

    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
      return null;
    }

    final parts = text.split('.');
    final whole = int.tryParse(parts.first);
    final fraction = parts.length == 2
        ? int.tryParse(parts[1].padRight(2, '0'))
        : 0;

    if (whole == null || fraction == null) return null;

    final amount = whole * 100 + fraction;

    if (amount <= 0 || amount > 9007199254740991) return null;

    return amount;
  }

  void _message(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _refreshHistory() {
    setState(() {
      _historyFuture = GivingService.loadHistory();
    });
  }

  Future<void> _openCheckout() async {
    final link = _checkoutUrl;
    if (link == null) return;

    final uri = Uri.parse(link);

    if (uri.scheme != 'https' || uri.host != 'checkout.paystack.com') {
      throw StateError('Invalid checkout link.');
    }

    final opened = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);

    if (!opened) {
      throw StateError('Could not open checkout.');
    }
    if (mounted && _reference != null) {
      _startAutomaticChecks();
    }
  }

  Future<void> _pay() async {
    if (_busy || !_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _busy = true;
      _requestId ??= const Uuid().v4();
    });

    try {
      final result = await GivingService.initialize(
        requestId: _requestId!,
        amountPesewas: _parseAmount(_amountController.text)!,
        category: _category,
      );

      if (!mounted) return;

      setState(() {
        _reference = result['reference'] as String;
        _checkoutUrl = result['authorization_url'] as String;
      });

      _refreshHistory();
      await _openCheckout();
    } catch (_) {
      _message(
        'Could not open checkout. Check giving history before starting '
        'another payment. You can retry this request.',
      );

      if (mounted) {
        _refreshHistory();
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _verify(String reference, {bool automatic = false}) async {
    if (_busy) return;

    setState(() => _busy = true);

    try {
      final status = await GivingService.verify(reference);

      if (!mounted) return;

      final finished =
          status == 'confirmed' || status == 'failed' || status == 'reversed';

      if (reference == _reference && finished) {
        _paymentTimer?.cancel();

        // Close the hosted browser after a verified successful payment.
        if (status == 'confirmed') {
          try {
            await closeInAppWebView();
          } catch (_) {
            // Some platforms do not support closing it programmatically.
          }
        }

        if (!mounted) return;

        _clearAttempt();
      }

      if (finished || !automatic) {
        final message = switch (status) {
          'confirmed' => 'Test payment confirmed. No real money was collected.',
          'failed' => 'The payment failed.',
          'reversed' => 'The payment was reversed.',
          _ =>
            'Payment is not confirmed yet. Complete checkout and check again.',
        };

        _message(message);
      }

      _refreshHistory();
    } catch (_) {
      if (!automatic) {
        _message('Could not verify the payment. Please try again later.');
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _clearAttempt() {
    _paymentTimer?.cancel();

    setState(() {
      _requestId = null;
      _reference = null;
      _checkoutUrl = null;
      _amountController.clear();
    });
  }

  String _money(dynamic value) {
    final amount = (value as num).toInt();
    final whole = amount ~/ 100;
    final fraction = (amount % 100).toString().padLeft(2, '0');

    return 'GH₵$whole.$fraction';
  }

  String _date(String value) {
    final date = DateTime.parse(value).toLocal();

    return '${date.day}/${date.month}/${date.year}';
  }

  EdgeInsets get _pagePadding {
    final width = MediaQuery.sizeOf(context).width;
    final horizontal = width > 680 ? (width - 640) / 2 : 20.0;

    return EdgeInsets.fromLTRB(horizontal, 20, horizontal, 100);
  }

  Widget _onlineTab() {
    final locked = _requestId != null;

    return ListView(
      padding: _pagePadding,
      children: [
        const Text(
          'Partner with us',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
            color: AppColors.darkText,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Give through Mobile Money or card using secure checkout.',
          style: TextStyle(color: AppColors.mutedText, height: 1.5),
        ),
        const SizedBox(height: 20),

        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8E7),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFF0E5C8)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.science_outlined, color: Color(0xFF94701E), size: 20),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Test mode · No real money will be collected.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: Color(0xFF806426),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
        Form(
          key: _formKey,
          child: MemberFormSection(
            title: 'Your contribution',
            children: [
              DropdownButtonFormField<String>(
                initialValue: _category,
                isExpanded: true,
                decoration: memberFieldDecoration(
                  label: 'Giving category',
                  icon: Icons.volunteer_activism_outlined,
                ),
                items: _categories.entries
                    .map(
                      (item) => DropdownMenuItem(
                        value: item.key,
                        child: Text(item.value),
                      ),
                    )
                    .toList(),
                onChanged: _busy || locked
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _category = value);
                        }
                      },
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _amountController,
                readOnly: _busy || locked,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.5,
                  color: AppColors.darkText,
                ),
                decoration:
                    memberFieldDecoration(
                      label: 'Amount',
                      icon: Icons.payments_outlined,
                      hint: '0.00',
                    ).copyWith(
                      prefixText: 'GH₵ ',
                      prefixStyle: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: AppColors.mutedText,
                      ),
                    ),
                validator: (value) {
                  if (_parseAmount(value ?? '') == null) {
                    return 'Enter an amount above zero, with up to 2 decimal places.';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : _checkoutUrl == null
                    ? _pay
                    : () async {
                        try {
                          await _openCheckout();
                        } catch (_) {
                          _message('Could not reopen checkout.');
                        }
                      },
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.lock_outline_rounded, size: 19),
                label: Text(
                  _busy
                      ? 'Please wait...'
                      : _checkoutUrl == null
                      ? 'Continue to test checkout'
                      : 'Reopen checkout',
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Payment details are entered securely with Paystack.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: AppColors.mutedText,
                ),
              ),
            ],
          ),
        ),

        if (_reference != null) ...[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE4EDF2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Awaiting confirmation',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'We check automatically after checkout. '
                  'If the result is delayed, you can check again below.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.mutedText,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _busy ? null : () => _verify(_reference!),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Check again'),
                ),
              ],
            ),
          ),
        ],

        if (locked)
          TextButton(
            onPressed: _busy
                ? null
                : () {
                    _clearAttempt();
                    _message(
                      'The previous request remains in giving history. '
                      'Check it before making another payment.',
                    );
                  },
            child: const Text('Start a different contribution'),
          ),
      ],
    );
  }

  Widget _transferTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _accountsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () {
                setState(() {
                  _accountsFuture = GivingService.loadTransferAccounts();
                });
              },
              child: const Text('Could not load transfer details. Retry'),
            ),
          );
        }

        final accounts = snapshot.data ?? [];

        return ListView(
          padding: _pagePadding,
          children: [
            const Text(
              'Transfer directly',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Use the approved details for your branch. '
              'Direct transfers require confirmation by the church.',
              style: TextStyle(color: AppColors.mutedText),
            ),
            const SizedBox(height: 20),
            if (accounts.isEmpty)
              const Text(
                'No payment details are available. Ensure your profile has '
                'a branch selected, or contact the church.',
              ),
            ...accounts.map((account) {
              final number = account['account_number'] as String;

              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        account['provider_name'] as String,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(account['account_name'] as String),
                      const SizedBox(height: 6),
                      SelectableText(
                        number,
                        style: const TextStyle(
                          fontSize: 18,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      if ((account['instructions'] as String? ?? '')
                          .trim()
                          .isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(account['instructions'] as String),
                      ],
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: number));
                          _message('Payment number copied.');
                        },
                        icon: const Icon(Icons.copy_outlined),
                        label: const Text('Copy number'),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Widget _historyTab() {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _historyFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: _refreshHistory,
              child: const Text('Could not load history. Retry'),
            ),
          );
        }

        final records = snapshot.data ?? [];

        return RefreshIndicator(
          onRefresh: () async {
            _refreshHistory();
            await _historyFuture;
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: _pagePadding,
            children: [
              const Text(
                'My giving history',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your latest 50 contributions. Test entries are labelled.',
                style: TextStyle(color: AppColors.mutedText),
              ),
              const SizedBox(height: 20),
              if (records.isEmpty) const Text('No contributions recorded yet.'),
              ...records.map((record) {
                final status = record['status'] as String;
                final reference = record['provider_reference'] as String?;
                final test = record['environment'] == 'test';

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _money(record['amount_pesewas']),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(_categories[record['category']] ?? 'Contribution'),
                        const SizedBox(height: 4),
                        Text(
                          _date(record['created_at'] as String),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.mutedText,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _statusBadges(status, test),
                        if (test && reference != null && status == 'pending')
                          TextButton.icon(
                            onPressed: _busy ? null : () => _verify(reference),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Check payment status'),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  void _startAutomaticChecks() {
    _paymentTimer?.cancel();
    _automaticChecks = 0;

    _paymentTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      if (!mounted || _reference == null) {
        timer.cancel();
        return;
      }

      if (_automaticChecks >= 24) {
        timer.cancel();
        return;
      }

      if (_busy) return;

      _automaticChecks++;
      await _verify(_reference!, automatic: true);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _reference != null) {
      _startAutomaticChecks();
      _verify(_reference!, automatic: true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _paymentTimer?.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFEAF6FB),
        appBar: AppBar(
          title: const Text('Giving'),
          centerTitle: false,
          titleSpacing: 20,
          backgroundColor: const Color(0xFFEAF6FB),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(66),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Container(
                height: 50,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(17),
                  border: Border.all(color: const Color(0xFFE0EAF0)),
                ),
                child: TabBar(
                  isScrollable: false,
                  tabAlignment: TabAlignment.fill,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: AppColors.primaryBlue,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  labelColor: Colors.white,
                  unselectedLabelColor: AppColors.mutedText,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  labelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  tabs: const [
                    Tab(text: 'Pay online'),
                    Tab(text: 'Transfer'),
                    Tab(text: 'History'),
                  ],
                ),
              ),
            ),
          ),
        ),
        body: MemberPageBackground(
          child: TabBarView(
            children: [_onlineTab(), _transferTab(), _historyTab()],
          ),
        ),
      ),
    );
  }
}
