import 'package:flutter/material.dart';
import '../core/api_service.dart';
import '../core/travel_theme.dart';
import '../core/validators.dart';
import '../widgets/travel_ui.dart';

class RegisterScreen extends StatefulWidget {
  final ValueChanged<AuthUser> onAuthenticated;
  final VoidCallback onShowLogin;
  const RegisterScreen({
    super.key,
    required this.onAuthenticated,
    required this.onShowLogin,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _adminInvite = TextEditingController();
  final Set<String> _selected = {'nature', 'food'};
  bool _hidePassword = true;
  bool _hideConfirm = true;
  bool _accepted = false;
  bool _busy = false;
  bool _accountCreated = false;
  bool _preferencesSaved = false;
  int _step = 0;
  int _days = 3;
  double _budget = 600;
  String _createdName = '';
  String _selectedRole = 'traveler';
  AuthUser? _createdUser;
  String? _preferencesWarning;

  @override
  void initState() {
    super.initState();
    _password.addListener(_refreshPasswordStrength);
  }

  void _refreshPasswordStrength() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _password.removeListener(_refreshPasswordStrength);
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _adminInvite.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _next() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_accepted) {
      _snack('Please read and accept the privacy notice to continue.');
      return;
    }
    FocusScope.of(context).unfocus();
    if (_selectedRole == 'admin') {
      await _registerAdmin();
    } else {
      setState(() => _step = 1);
    }
  }

  Future<void> _registerAdmin() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final user = await ApiService.instance.register(
        name: _name.text,
        email: _email.text,
        password: _password.text,
        role: 'admin',
        adminInviteCode: _adminInvite.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _createdUser = user;
        _createdName = user.name;
        _accountCreated = true;
        _preferencesSaved = true; // Admins do not need travel preferences.
      });
    } catch (error) {
      if (mounted) _snack(error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _register() async {
    if (_selected.isEmpty) {
      _snack('Choose at least one interest to personalize your trip.');
      return;
    }
    setState(() => _busy = true);
    try {
      if (!_accountCreated) {
        final user = await ApiService.instance.register(
          name: _name.text,
          email: _email.text,
          password: _password.text,
          role: 'traveler',
        );
        _createdUser = user;
        _createdName = user.name;
        _accountCreated = true;
      }
      await ApiService.instance.savePreferences(
        interests: _selected.toList(),
        budget: _budget,
        days: _days,
      );
      if (!mounted) return;
      setState(() {
        _preferencesSaved = true;
        _preferencesWarning = null;
      });
    } catch (error) {
      if (!mounted) return;
      if (_accountCreated) {
        setState(() => _preferencesWarning =
            'Your account exists, but travel preferences were not saved: $error');
      } else {
        _snack(error.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  
void _showPrivacyNotice() {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF10273A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),

      title: const Row(
        children: [
          Icon(
            Icons.privacy_tip_outlined,
            color: Color(0xFF59F0D0),
            size: 28,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Privacy Notice',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),

      content: const SizedBox(
        width: 550,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Smart Travel Malaysia',
                style: TextStyle(
                  color: Color(0xFF59F0D0),
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Last updated: 21 October 2026',
                style: TextStyle(
                  color: Color(0xFFA8BDC9),
                  fontSize: 12,
                ),
              ),
              SizedBox(height: 20),

              Text(
                '1. Information We Collect',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'We collect your name, email address, '
                'account role, and securely hashed password. '
                'Travelers may also provide travel interests, '
                'preferred budgets, and trip durations.',
              ),
              SizedBox(height: 18),

              Text(
                '2. How We Use Your Information',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Your information supports account registration, '
                'secure login, personalized travel experiences, '
                'and password recovery.',
              ),
              SizedBox(height: 18),

              Text(
                '3. Data Protection',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Account information is stored in our configured '
                'MySQL database. Passwords are securely hashed. '
                'We use authentication and access controls to '
                'help protect your information.',
              ),
              SizedBox(height: 18),

              Text(
                '4. Email Verification',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Password-reset verification codes may be sent '
                'to your registered email address using an '
                'email service provider.',
              ),
              SizedBox(height: 18),

              Text(
                '5. Your Privacy Choices',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'You may contact the project administrator '
                'to request assistance with accessing, '
                'correcting, or deleting your information. '
                'Self-service deletion is not yet available.',
              ),
              SizedBox(height: 18),

              Text(
                '6. Academic Prototype',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Smart Travel Malaysia is currently an academic '
                'prototype. Privacy and data-management '
                'procedures will be expanded before public release.',
              ),
              SizedBox(height: 18),

              Text(
                'By continuing, you acknowledge that you have '
                'read this Privacy Notice.',
                style: TextStyle(
                  color: Color(0xFFA8BDC9),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),

      actions: [
        FilledButton(
          onPressed: () {
            Navigator.of(dialogContext).pop();
          },
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

  @override
  Widget build(BuildContext context) => Scaffold(
        body: GlowBackground(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 820;
                if (wide) {
                  return Padding(
                    padding: const EdgeInsets.all(22),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 10,
                          child: ScenicHero(
                              height: constraints.maxHeight - 44, spacious: true),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          flex: 11,
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 28, vertical: 24),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 500),
                                child: _content(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 38),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 530),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const ScenicHero(height: 245),
                          const SizedBox(height: 27),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: _content(),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );

  Widget _content() {
    if (_accountCreated && _preferencesSaved) return _successContent();
    return Column(
      key: const ValueKey('register-flow'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StepIndicator(step: _step),
        const SizedBox(height: 24),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(.06, .01),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: _step == 0 ? _credentialsStep() : _interestsStep(),
        ),
      ],
    );
  }

  Widget _credentialsStep() => Column(
        key: const ValueKey('credentials'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Start Your\nNext Chapter',
              style: TextStyle(
                color: TravelColors.white,
                fontSize: 36,
                fontWeight: FontWeight.w900,
                height: 1.09,
                letterSpacing: -.6,
              )),
          const SizedBox(height: 11),
          const Text('Create an account to unlock meaningful journeys,\n'
              'hidden gems and personalized adventures.',
              style: TextStyle(
                  color: TravelColors.muted, height: 1.5, fontSize: 13)),
          const SizedBox(height: 24),
          Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _fieldLabel('REGISTER AS'),
                Row(
                  children: [
                    Expanded(child: _roleCard(
                      role: 'traveler',
                      title: 'User',
                      subtitle: 'Explore & plan trips',
                      icon: Icons.travel_explore_rounded,
                    )),
                    const SizedBox(width: 12),
                    Expanded(child: _roleCard(
                      role: 'admin',
                      title: 'Admin',
                      subtitle: 'Manage the platform',
                      icon: Icons.admin_panel_settings_rounded,
                    )),
                  ],
                ),
                const SizedBox(height: 22),
                _fieldLabel('FULL NAME'),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Aina Sofea',
                    prefixIcon: Icon(Icons.person_outline_rounded,
                        color: TravelColors.muted),
                    counterText: '',
                  ),
                  validator: TravelValidators.name,
                ),
                const SizedBox(height: 17),
                _fieldLabel('EMAIL ADDRESS'),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    hintText: 'you@example.com',
                    prefixIcon: Icon(Icons.alternate_email_rounded,
                        color: TravelColors.muted),
                  ),
                  validator: TravelValidators.email,
                ),
                const SizedBox(height: 17),
                _fieldLabel('PASSWORD'),
                TextFormField(
                  controller: _password,
                  obscureText: _hidePassword,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: InputDecoration(
                    hintText: 'Create a strong password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded,
                        color: TravelColors.muted),
                    suffixIcon: IconButton(
                      tooltip: _hidePassword ? 'Show password' : 'Hide password',
                      onPressed: () => setState(() => _hidePassword = !_hidePassword),
                      icon: Icon(_hidePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined),
                    ),
                  ),
                  validator: TravelValidators.password,
                ),
                const SizedBox(height: 11),
                _passwordMeter(),
                const SizedBox(height: 17),
                _fieldLabel('CONFIRM PASSWORD'),
                TextFormField(
                  controller: _confirm,
                  obscureText: _hideConfirm,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    hintText: 'Repeat your password',
                    prefixIcon: const Icon(Icons.verified_user_outlined,
                        color: TravelColors.muted),
                    suffixIcon: IconButton(
                      tooltip: _hideConfirm ? 'Show password' : 'Hide password',
                      onPressed: () => setState(() => _hideConfirm = !_hideConfirm),
                      icon: Icon(_hideConfirm
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined),
                    ),
                  ),
                  validator: (v) =>
                      TravelValidators.confirmPassword(v, _password.text),
                ),
                if (_selectedRole == 'admin') ...[
                  const SizedBox(height: 19),
                  _fieldLabel('ADMIN INVITE CODE'),
                  TextFormField(
                    controller: _adminInvite,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      hintText: 'Enter your private admin code',
                      prefixIcon: Icon(Icons.key_rounded,
                          color: TravelColors.muted),
                    ),
                    validator: (value) => _selectedRole == 'admin' &&
                            (value == null || value.trim().isEmpty)
                        ? 'Admin invite code is required.'
                        : null,
                  ),
                  const SizedBox(height: 9),
                  const Text(
                    'Administrator registration is restricted. The code is '
                    'validated by the server, not by this form.',
                    style: TextStyle(color: TravelColors.muted, fontSize: 12,
                        height: 1.4),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Checkbox(
                value: _accepted,
                onChanged: (v) => setState(() => _accepted = v ?? false),
                activeColor: TravelColors.mint,
                checkColor: TravelColors.background,
              ),
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('I agree to the ',
                        style: TextStyle(color: TravelColors.muted, fontSize: 12)),
                    GestureDetector(
                      onTap: _showPrivacyNotice,
                      child: const Text('registration privacy notice',
                          style: TextStyle(
                              color: TravelColors.mint,
                              fontSize: 12,
                              decoration: TextDecoration.underline)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          GradientButton(
            label: _selectedRole == 'admin' ? 'Create admin account' : 'Continue',
            onPressed: _busy ? null : _next,
            busy: _busy,
            icon: _selectedRole == 'admin'
                ? Icons.admin_panel_settings_rounded : Icons.arrow_forward_rounded,
          ),
          const SizedBox(height: 22),
          Center(
            child: TextButton(
              onPressed: widget.onShowLogin,
              child: const Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: 'Already have an account? ',
                        style: TextStyle(color: TravelColors.muted)),
                    TextSpan(text: 'Log in',
                        style: TextStyle(
                            color: TravelColors.mint,
                            fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          ),
        ],
      );

  Widget _roleCard({
    required String role,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _selectedRole == role;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Register as $title',
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: _busy ? null : () => setState(() => _selectedRole = role),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 15),
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(colors: [Color(0xFF174857),
                    Color(0xFF153552)])
                : null,
            color: selected ? null : TravelColors.card,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(
              color: selected ? TravelColors.mint : TravelColors.border,
              width: selected ? 1.7 : 1,
            ),
            boxShadow: selected ? [BoxShadow(
              color: TravelColors.mint.withValues(alpha: .12),
              blurRadius: 18,
            )] : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(icon, color: selected ? TravelColors.mint
                    : TravelColors.muted, size: 27),
                const Spacer(),
                Icon(selected ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
                    color: selected ? TravelColors.mint : TravelColors.muted,
                    size: 20),
              ]),
              const SizedBox(height: 13),
              Text(title, style: const TextStyle(
                color: TravelColors.white,
                fontWeight: FontWeight.w900,
                fontSize: 16,
              )),
              const SizedBox(height: 4),
              Text(subtitle, maxLines: 2, style: const TextStyle(
                color: TravelColors.muted,
                fontSize: 11,
                height: 1.35,
              )),
            ],
          ),
        ),
      ),
    );
  }

  Widget _interestsStep() => Column(
        key: const ValueKey('interests'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Back to your details',
                onPressed: _busy || _accountCreated
                    ? null
                    : () => setState(() => _step = 0),
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: TravelColors.white),
              ),
              const SizedBox(width: 4),
              const Text('MAKE IT YOURS',
                  style: TextStyle(
                    color: TravelColors.mint,
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                    letterSpacing: 2,
                  )),
            ],
          ),
          const SizedBox(height: 16),
          const Text('What moves\nyou?',
              style: TextStyle(
                  color: TravelColors.white,
                  fontSize: 36,
                  height: 1.07,
                  fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          const Text('Choose your travel passions. These will help us\n'
              'personalize recommendations and ExploreQuest missions.',
              style: TextStyle(color: TravelColors.muted, height: 1.5)),
          const SizedBox(height: 23),
          LayoutBuilder(builder: (context, layout) {
            final itemWidth = (layout.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final option in interests)
                  SizedBox(
                    width: itemWidth,
                    child: InterestCard(
                      option: option,
                      selected: _selected.contains(option.id),
                      onTap: () => setState(() {
                        if (_selected.contains(option.id)) {
                          _selected.remove(option.id);
                        } else {
                          _selected.add(option.id);
                        }
                      }),
                    ),
                  ),
              ],
            );
          }),
          const SizedBox(height: 27),          
_cardSetting(
  icon: Icons.account_balance_wallet_outlined,
  label: 'TYPICAL TRIP BUDGET',
  value: 'RM ${_budget.round()}',
  child: Slider(
    min: 100,
    max: 10000,
    divisions: 99,
    label: 'RM ${_budget.round()}',
    value: _budget,
    activeColor: TravelColors.mint,
    onChanged: (v) => setState(() => _budget = v),
  ),
),

          const SizedBox(height: 12),
          _cardSetting(
            icon: Icons.calendar_month_outlined,
            label: 'TYPICAL TRIP LENGTH',
            value: '$_days ${_days == 1 ? 'day' : 'days'}',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton.filledTonal(
                  tooltip: 'Remove one day',
                  onPressed: _days <= 1 ? null : () => setState(() => _days--),
                  icon: const Icon(Icons.remove_rounded),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: Text('$_days',
                      style: const TextStyle(
                          fontSize: 19, fontWeight: FontWeight.w900)),
                ),
                IconButton.filledTonal(
                  tooltip: 'Add one day',
                  onPressed: _days >= 7 ? null : () => setState(() => _days++),
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          ),
          if (_preferencesWarning != null) ...[
            const SizedBox(height: 16),
            Text(_preferencesWarning!,
                style: const TextStyle(color: TravelColors.coral, fontSize: 13)),
          ],
          const SizedBox(height: 24),
          GradientButton(
            label: _accountCreated ? 'Retry saving interests' : 'Create my account',
            onPressed: _busy ? null : _register,
            busy: _busy,
            icon: Icons.auto_awesome_rounded,
          ),
          const SizedBox(height: 16),
          const Center(
            child: Text('Your adventure starts with you.',
                style: TextStyle(
                    color: TravelColors.muted,
                    fontSize: 12,
                    fontStyle: FontStyle.italic)),
          ),
        ],
      );

  Widget _cardSetting({
    required IconData icon,
    required String label,
    required String value,
    required Widget child,
  }) => Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        decoration: BoxDecoration(
          color: TravelColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: TravelColors.border),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Icon(icon, color: TravelColors.mint, size: 19),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(label,
                      style: const TextStyle(
                        color: TravelColors.muted,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                      )),
                ),
                Text(value,
                    style: const TextStyle(
                        color: TravelColors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 14)),
              ],
            ),
            child,
          ],
        ),
      );

  Widget _passwordMeter() {
    final score = TravelValidators.passwordStrength(_password.text);
    final label = _password.text.isEmpty
        ? 'Use 8+ characters, a letter and a number'
        : score <= 1
            ? 'Weak password'
            : score == 2
                ? 'Good start'
                : score == 3
                    ? 'Strong password'
                    : 'Excellent password';
    final active = score <= 1
        ? TravelColors.coral
        : score == 2
            ? const Color(0xFFFFC978)
            : TravelColors.mint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          for (var i = 0; i < 4; i++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                height: 5,
                decoration: BoxDecoration(
                  color: i < score ? active : TravelColors.border,
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
            if (i < 3) const SizedBox(width: 6),
          ],
        ]),
        const SizedBox(height: 7),
        Text(label,
            style: const TextStyle(color: TravelColors.muted, fontSize: 11)),
      ],
    );
  }

  Widget _successContent() => Column(
        key: const ValueKey('success'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 20),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: .7, end: 1),
            duration: const Duration(milliseconds: 650),
            curve: Curves.elasticOut,
            builder: (context, scale, child) => Transform.scale(
              scale: scale,
              child: child,
            ),
            child: Container(
              width: 115,
              height: 115,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: TravelColors.mint.withOpacity(.13),
                shape: BoxShape.circle,
                border: Border.all(color: TravelColors.mint.withOpacity(.6)),
              ),
              child: const Icon(Icons.verified_rounded,
                  size: 65, color: TravelColors.mint),
            ),
          ),
          const SizedBox(height: 25),
          Text('Welcome aboard,\n$_createdName!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: TravelColors.white,
                fontSize: 32,
                height: 1.15,
                fontWeight: FontWeight.w900,
              )),
          const SizedBox(height: 13),
          Text(_createdUser?.isAdmin == true
              ? 'Admin account verified. Your management dashboard is ready.'
              : 'Your account and travel preferences are saved.\n'
                'Your next Malaysian adventure is waiting.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: TravelColors.muted, height: 1.6)),
          const SizedBox(height: 30),
          GradientButton(
            label: _createdUser?.isAdmin == true
                ? 'Open Admin Dashboard' : 'Enter Smart Travel',
            onPressed: _createdUser == null ? null
                : () => widget.onAuthenticated(_createdUser!),
            icon: Icons.explore_rounded,
          ),
        ],
      );

  Widget _fieldLabel(String label) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: Text(label,
            style: const TextStyle(
              color: TravelColors.muted,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.1,
            )),
      );
}
