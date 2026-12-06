import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../shared/widgets/member_form_section.dart';
import '../../../../shared/widgets/member_page_background.dart';
import '../../data/password_rules.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({
    super.key,
    this.initialEmail = '',
    this.initialError,
    this.onCancel,
  });
  final String initialEmail;
  final String? initialError;
  final VoidCallback? onCancel;
  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _email;
  final _code = TextEditingController();
  Timer? _timer;
  int _cooldown = 0;
  bool _busy = false, _sent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail);
    _error = widget.initialError;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    _cooldown = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_cooldown > 0) _cooldown--;
      });
      if (_cooldown == 0) timer.cancel();
    });
  }

  Future<void> _send() async {
    if (_busy || _cooldown > 0 || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final redirect = kIsWeb
          ? '${Uri.base.origin}${Uri.base.path}'
          : 'com.miraclemanna.church://login-callback/';
      await Supabase.instance.client.auth.resetPasswordForEmail(
        _email.text.trim(),
        redirectTo: redirect,
      );
      if (!mounted) return;
      setState(() {
        _sent = true;
        _code.clear();
        _startCooldown();
      });
    } on AuthException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.code == 'over_email_send_rate_limit'
              ? 'Too many email requests. Please wait before trying again.'
              : 'Could not send the reset email. Please try again or contact the church.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not send the reset email. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    if (_busy) return;
    if (!RegExp(r'^\d{6,10}$').hasMatch(_code.text.trim())) {
      setState(
        () => _error = 'Enter the numeric recovery code from your email.',
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await Supabase.instance.client.auth.verifyOTP(
        email: _email.text.trim(),
        token: _code.text.trim(),
        type: OtpType.recovery,
      );
      if (result.session == null) throw StateError('Missing recovery session');
      // AuthGate receives passwordRecovery and opens Set new password at the root.
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'The code could not be verified. Check your connection and use the newest email, or request a new one.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _cancel() {
    if (widget.onCancel != null) {
      widget.onCancel!();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reset password')),
    body: MemberPageBackground(
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: MemberFormSection(
                title: _sent ? 'Check your email' : 'Forgot your password?',
                subtitle: _sent
                    ? 'If an account exists for this email, a reset email has been requested. Check your inbox and spam folder.'
                    : 'Enter the email address you use for Miracle Manna Church.',
                children: [
                  Form(
                    key: _form,
                    child: TextFormField(
                      controller: _email,
                      enabled: !_busy && !_sent,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.email],
                      validator: validateRecoveryEmail,
                      onFieldSubmitted: (_) => _send(),
                      decoration: memberFieldDecoration(
                        label: 'Email address',
                        icon: Icons.email_outlined,
                      ),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _busy || _cooldown > 0 ? null : _send,
                    icon: const Icon(Icons.mail_outline),
                    label: Text(
                      _busy
                          ? 'Please wait…'
                          : _cooldown > 0
                          ? 'Resend in ${_cooldown}s'
                          : _sent
                          ? 'Resend reset email'
                          : 'Send reset email',
                    ),
                  ),
                  if (_sent) ...[
                    const SizedBox(height: 18),
                    const Text(
                      'Open the reset link on the device and browser where you requested it. It will open the Set new password screen.',
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'If your email includes a recovery code, you can enter it here instead. This also works when reading the email on another device.',
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _code,
                      enabled: !_busy,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _verifyCode(),
                      decoration: memberFieldDecoration(
                        label: 'Recovery code',
                        icon: Icons.password_outlined,
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _busy ? null : _verifyCode,
                      child: const Text('Verify code'),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() {
                              _sent = false;
                              _code.clear();
                              _error = null;
                            }),
                      child: const Text('Use another email address'),
                    ),
                  ],
                  TextButton(
                    onPressed: _busy ? null : _cancel,
                    child: const Text('Back'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
