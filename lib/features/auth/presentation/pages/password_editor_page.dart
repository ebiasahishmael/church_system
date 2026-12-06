import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../shared/widgets/member_form_section.dart';
import '../../../../shared/widgets/member_page_background.dart';
import '../../data/password_rules.dart';
import 'forgot_password_page.dart';

class PasswordEditorPage extends StatefulWidget {
  const PasswordEditorPage({
    super.key,
    this.recovery = false,
    this.onCompleted,
  });
  final bool recovery;
  final VoidCallback? onCompleted;
  @override
  State<PasswordEditorPage> createState() => _PasswordEditorPageState();
}

class _PasswordEditorPageState extends State<PasswordEditorPage> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController(),
      _password = TextEditingController(),
      _confirm = TextEditingController(),
      _nonce = TextEditingController();
  late final String? _userId;
  bool _busy = false, _saved = false, _needsNonce = false;
  bool _hideCurrent = true, _hideNew = true, _hideConfirm = true;
  String? _error, _notice;

  @override
  void initState() {
    super.initState();
    _userId = Supabase.instance.client.auth.currentUser?.id;
  }

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    _nonce.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || _saved || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final auth = Supabase.instance.client.auth;
    if (_userId == null || auth.currentUser?.id != _userId) {
      setState(
        () => _error =
            'Your session has ended. Sign in or request a new reset email.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      if (!widget.recovery) {
        final email = auth.currentUser?.email;
        if (email == null) {
          throw StateError('Use password recovery for your account.');
        }
        // Verify the current password even if the server does not require it.
        final response = await auth.signInWithPassword(
          email: email,
          password: _current.text,
        );
        if (response.user?.id != _userId || auth.currentUser?.id != _userId) {
          throw StateError('Your account changed. Please sign in again.');
        }
      }
      if (auth.currentUser?.id != _userId) {
        throw StateError('Your session has ended.');
      }
      await auth.updateUser(
        UserAttributes(
          password: _password.text,
          currentPassword: widget.recovery ? null : _current.text,
          nonce: _needsNonce ? _nonce.text.trim() : null,
        ),
      );
      if (!mounted) return;
      TextInput.finishAutofillContext();
      _current.clear();
      _password.clear();
      _confirm.clear();
      _nonce.clear();
      setState(() => _saved = true);
    } on AuthException catch (error) {
      if (!mounted) return;
      if (const {
        'reauthentication_needed',
        'reauthentication_not_valid',
      }.contains(error.code)) {
        setState(() {
          _needsNonce = true;
          _error =
              'Email verification is required. Send a verification code, then enter it below.';
        });
      } else {
        setState(
          () => _error = error.code == 'invalid_credentials'
              ? 'The current password is incorrect.'
              : error.message,
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is StateError
              ? error.message.toString()
              : 'Could not update the password. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendNonce() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await Supabase.instance.client.auth.reauthenticate();
      if (mounted) {
        setState(() => _notice = 'Check your email for the verification code.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not send the code. Please wait and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelRecovery() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not sign out. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    bool obscure,
    VoidCallback toggle,
    String? Function(String?) validate, {
    bool last = false,
  }) => TextFormField(
    controller: controller,
    enabled: !_busy,
    obscureText: obscure,
    autocorrect: false,
    enableSuggestions: false,
    autofillHints: [
      controller == _current
          ? AutofillHints.password
          : AutofillHints.newPassword,
    ],
    textInputAction: last ? TextInputAction.done : TextInputAction.next,
    onFieldSubmitted: (_) {
      if (last) {
        _save();
      } else {
        FocusScope.of(context).nextFocus();
      }
    },
    validator: validate,
    decoration: memberFieldDecoration(label: label, icon: Icons.lock_outline)
        .copyWith(
          suffixIcon: IconButton(
            onPressed: _busy ? null : toggle,
            tooltip: obscure ? 'Show password' : 'Hide password',
            icon: Icon(
              obscure
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
            ),
          ),
        ),
  );

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    final hasEmailPassword =
        user?.identities?.any((i) => i.provider == 'email') ?? false;
    return PopScope(
      canPop: !widget.recovery && !_busy,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.recovery,
          title: Text(widget.recovery ? 'Set new password' : 'Change password'),
        ),
        body: MemberPageBackground(
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: MemberFormSection(
                    title: _saved
                        ? 'Password updated'
                        : widget.recovery
                        ? 'Choose a new password'
                        : 'Keep your account secure',
                    subtitle: _saved
                        ? 'Use your new password the next time you sign in.'
                        : widget.recovery
                        ? 'Your recovery email has been verified.'
                        : 'Verify your current password and choose a new one.',
                    children: [
                      if (_saved) ...[
                        const Icon(
                          Icons.check_circle_outline,
                          size: 56,
                          color: Color(0xFF25856A),
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: () {
                            if (widget.onCompleted != null) {
                              widget.onCompleted!();
                            } else {
                              Navigator.of(context).pop();
                            }
                          },
                          child: const Text('Continue'),
                        ),
                      ] else if (!widget.recovery && !hasEmailPassword) ...[
                        const Text(
                          'This account uses a sign-in provider. To set an email password, verify your email using the password-reset flow.',
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => ForgotPasswordPage(
                                initialEmail: user?.email ?? '',
                              ),
                            ),
                          ),
                          child: const Text('Request password reset'),
                        ),
                      ] else ...[
                        AutofillGroup(
                          child: Form(
                            key: _form,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (!widget.recovery) ...[
                                  _field(
                                    _current,
                                    'Current password',
                                    _hideCurrent,
                                    () => setState(
                                      () => _hideCurrent = !_hideCurrent,
                                    ),
                                    (value) => value == null || value.isEmpty
                                        ? 'Enter your current password.'
                                        : null,
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                _field(
                                  _password,
                                  'New password',
                                  _hideNew,
                                  () => setState(() => _hideNew = !_hideNew),
                                  (value) {
                                    final error = validateNewPassword(value);
                                    if (error != null) return error;
                                    if (!widget.recovery &&
                                        value == _current.text) {
                                      return 'Choose a different password.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 16),
                                _field(
                                  _confirm,
                                  'Confirm new password',
                                  _hideConfirm,
                                  () => setState(
                                    () => _hideConfirm = !_hideConfirm,
                                  ),
                                  (value) => value != _password.text
                                      ? 'Passwords do not match.'
                                      : null,
                                  last: !_needsNonce,
                                ),
                                if (_needsNonce) ...[
                                  const SizedBox(height: 16),
                                  OutlinedButton(
                                    onPressed: _busy ? null : _sendNonce,
                                    child: const Text('Send verification code'),
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: _nonce,
                                    enabled: !_busy,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    decoration: memberFieldDecoration(
                                      label: 'Verification code',
                                      icon: Icons.password_outlined,
                                    ),
                                    validator: (value) =>
                                        value == null || value.trim().isEmpty
                                        ? 'Enter the verification code.'
                                        : null,
                                    onFieldSubmitted: (_) => _save(),
                                    textInputAction: TextInputAction.done,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Use at least 8 characters. A long, unique password is best.',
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
                        if (_notice != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(_notice!),
                          ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _busy ? null : _save,
                          child: Text(_busy ? 'Saving…' : 'Save new password'),
                        ),
                        if (!widget.recovery)
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => Navigator.of(context).push<void>(
                                    MaterialPageRoute(
                                      builder: (_) => ForgotPasswordPage(
                                        initialEmail: user?.email ?? '',
                                      ),
                                    ),
                                  ),
                            child: const Text('Forgot your current password?'),
                          ),
                        if (widget.recovery)
                          TextButton(
                            onPressed: _busy ? null : _cancelRecovery,
                            child: const Text('Cancel and sign out'),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
