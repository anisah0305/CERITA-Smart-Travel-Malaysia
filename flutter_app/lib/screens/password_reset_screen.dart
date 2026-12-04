import 'package:flutter/material.dart';
import '../core/api_service.dart';
import '../core/travel_theme.dart';
import '../core/validators.dart';
import '../widgets/travel_ui.dart';

/// Email-verified password recovery for both Traveler and Admin accounts.
/// The 6-digit code is verified by Node.js, never by Flutter alone.
class PasswordResetScreen extends StatefulWidget {
  final String initialEmail;

  const PasswordResetScreen({super.key, this.initialEmail = ''});

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _emailKey = GlobalKey<FormState>();
  final _resetKey = GlobalKey<FormState>();
  late final TextEditingController _email;
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _codeRequested = false;
  bool _busy = false;
  bool _hidden = true;
  bool _hideConfirm = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    if (!_emailKey.currentState!.validate() || _busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      await ApiService.instance.requestPasswordReset(email: _email.text);
      if (mounted) setState(() => _codeRequested = true);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (!_resetKey.currentState!.validate() || _busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      await ApiService.instance.resetPassword(
        email: _email.text,
        code: _code.text,
        newPassword: _password.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password updated! Please sign in with your new password.')),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Password Recovery')),
        body: GlowBackground(
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Container(
                    padding: const EdgeInsets.all(25),
                    decoration: BoxDecoration(
                      color: TravelColors.card,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: TravelColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: TravelColors.mint.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: const Icon(Icons.mark_email_read_outlined,
                                size: 35, color: TravelColors.mint),
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text('Secure your next adventure',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900,
                              color: TravelColors.white)),
                        const SizedBox(height: 12),
                        Text(
                          _codeRequested
                              ? 'Check your inbox for a six-digit code. It expires in 10 minutes. Choose a different, strong password.'
                              : 'Verify your email to reset your password. This is required after three incorrect login attempts.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: TravelColors.muted, height: 1.5),
                        ),
                        const SizedBox(height: 25),
                        Form(
                          key: _emailKey,
                          child: TextFormField(
                            controller: _email,
                            enabled: !_codeRequested && !_busy,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            decoration: const InputDecoration(
                              labelText: 'Registered email address',
                              prefixIcon: Icon(Icons.alternate_email_rounded),
                            ),
                            validator: TravelValidators.email,
                          ),
                        ),
                        const SizedBox(height: 17),
                        if (_codeRequested) ...[
                          Form(
                            key: _resetKey,
                            child: Column(
                              children: [
                                TextFormField(
                                  controller: _code,
                                  maxLength: 6,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: '6-digit verification code',
                                    prefixIcon: Icon(Icons.pin_outlined),
                                  ),
                                  validator: (value) =>
                                      RegExp(r'^\d{6}$').hasMatch(value?.trim() ?? '')
                                          ? null : 'Enter the six-digit code from your email.',
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: _password,
                                  obscureText: _hidden,
                                  decoration: InputDecoration(
                                    labelText: 'New password',
                                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(() => _hidden = !_hidden),
                                      icon: Icon(_hidden
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined),
                                    ),
                                  ),
                                  validator: TravelValidators.password,
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  controller: _confirm,
                                  obscureText: _hideConfirm,
                                  decoration: InputDecoration(
                                    labelText: 'Confirm new password',
                                    prefixIcon: const Icon(Icons.verified_user_outlined),
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(() => _hideConfirm = !_hideConfirm),
                                      icon: Icon(_hideConfirm
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined),
                                    ),
                                  ),
                                  validator: (value) => value == _password.text
                                      ? null : 'Passwords do not match.',
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          GradientButton(
                            label: 'Set new password',
                            busy: _busy,
                            onPressed: _busy ? null : _reset,
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: _busy ? null : _requestCode,
                            child: const Text('Send another code'),
                          ),
                          TextButton(
                            onPressed: _busy ? null : () => setState(() {
                              _codeRequested = false;
                              _error = null;
                              _code.clear();
                            }),
                            child: const Text('Use another email'),
                          ),
                        ] else ...[
                          GradientButton(
                            label: 'Email me a reset code',
                            busy: _busy,
                            onPressed: _busy ? null : _requestCode,
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 15),
                          Text(_error!,
                            style: const TextStyle(color: Color(0xFFFFA4A9))),
                        ],
                        const SizedBox(height: 15),
                        const Text(
                          'For security, the app never reveals whether an email is registered. Never share the verification code.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: TravelColors.muted),
                        ),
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
