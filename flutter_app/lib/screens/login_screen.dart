import 'package:flutter/material.dart';
import '../core/api_service.dart';
import '../core/travel_theme.dart';
import '../core/validators.dart';
import '../widgets/travel_ui.dart';
import 'password_reset_screen.dart';

class LoginScreen extends StatefulWidget {
  final ValueChanged<AuthUser> onAuthenticated;
  final VoidCallback onBackToRegister;
  const LoginScreen({
    super.key,
    required this.onAuthenticated,
    required this.onBackToRegister,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _key = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _hidden = true;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_key.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final user = await ApiService.instance.login(
        email: _email.text,
        password: _password.text,
      );
      if (mounted) widget.onAuthenticated(user);
    } catch (error) {
      if (mounted) {
        if (error is ApiException && error.status == 423) {
          _showResetRequired();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(error.toString())),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openPasswordReset() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PasswordResetScreen(initialEmail: _email.text.trim()),
    ));
  }

  void _showResetRequired() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Password reset required'),
        content: const Text(
          'Three incorrect passwords were entered. To protect this account, '
          'you must verify your email and choose a new password before signing in again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _openPasswordReset();
            },
            child: const Text('Reset password'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GlowBackground(
          child: SafeArea(
            child: LayoutBuilder(builder: (context, constraints) {
              final wide = constraints.maxWidth >= 820;
              final form = Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 510),
                  child: _loginForm(),
                ),
              );
              if (wide) {
                return Padding(
                  padding: const EdgeInsets.all(22),
                  child: Row(children: [
                    Expanded(
                      flex: 10,
                      child: ScenicHero(
                          height: constraints.maxHeight - 44, spacious: true),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 11,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(28),
                        child: form,
                      ),
                    ),
                  ]),
                );
              }
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 42),
                child: Column(children: [
                  const ScenicHero(height: 245),
                  const SizedBox(height: 28),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: form,
                  ),
                ]),
              );
            }),
          ),
        ),
      );

  Widget _loginForm() => Form(
        key: _key,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Welcome \nBack, Traveler.',
                style: TextStyle(
                    color: TravelColors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    height: 1.1)),
            const SizedBox(height: 13),
            const Text('Your Next Adventure Is Just One Login Away.',
                style: TextStyle(color: TravelColors.muted, height: 1.5)),
            const SizedBox(height: 29),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Email address',
                prefixIcon: Icon(Icons.alternate_email_rounded),
              ),
              validator: TravelValidators.email,
            ),
            const SizedBox(height: 15),
            TextFormField(
              controller: _password,
              obscureText: _hidden,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) { if (!_busy) _submit(); },
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _hidden ? 'Show password' : 'Hide password',
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(_hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                ),
              ),
              validator: (value) => (value ?? '').isEmpty
                  ? 'Enter your password'
                  : null,
            ),
            const SizedBox(height: 27),
            GradientButton(
              label: 'Log in',
              busy: _busy,
              onPressed: _busy ? null : _submit,
            ),
            const SizedBox(height: 7),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _openPasswordReset,
                icon: const Icon(Icons.lock_reset_rounded),
                label: const Text('Forgot password?'),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: widget.onBackToRegister,
              child: const Text.rich(
                TextSpan(children: [
                  TextSpan(text: 'New to Smart Travel? ',
                      style: TextStyle(color: TravelColors.muted)),
                  TextSpan(text: 'Create an account',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: TravelColors.mint)),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: TravelColors.card,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: TravelColors.border),
              ),
              child: const Row(children: [
                Icon(Icons.shield_outlined, color: TravelColors.mint),
                SizedBox(width: 12),
                Expanded(child: Text(
                  'For your security, 3 incorrect login passwords require a verified email password reset.',
                  style: TextStyle(color: TravelColors.muted, fontSize: 12),
                )),
              ]),
            ),
          ],
        ),
      );
}
