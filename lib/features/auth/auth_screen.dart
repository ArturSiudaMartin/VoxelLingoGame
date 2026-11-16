import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/models/user_profile.dart';
import '../../services/auth/auth_service.dart';
import '../../state/session.dart';
import '../../theme/app_theme.dart';
import '../../theme/palette.dart';
import '../../widgets/backgrounds/globe_background.dart';
import '../../widgets/responsive.dart';
import '../../widgets/voxel_ui.dart';

/// Sign in / sign up.
///
/// The globe is the hero at the top — the world you're about to travel —
/// and the form is a sheet that rises from the bottom edge, so a phone has
/// no dead space and a wide screen puts the two side by side.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();

  bool _isSignUp = false;
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });

    final session = context.read<Session>();
    try {
      if (_isSignUp) {
        await session.signUp(
          email: _email.text,
          password: _password.text,
          displayName: _name.text,
        );
      } else {
        await session.signIn(email: _email.text, password: _password.text);
      }
      TextInput.finishAutofillContext();
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      // Never show raw exceptions: they can carry file paths or SQL. Log in
      // debug builds only.
      if (kDebugMode) debugPrint('Auth failed: $e');
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _password.clear();
      }
    }
  }

  Future<void> _social(AuthProvider provider) async {
    setState(() => _error = null);
    try {
      await context.read<Session>().signInWithProvider(provider);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = Breakpoints.isSpacious(context);
    final hero = _Hero(compact: !wide);
    final form = _formCard(wide);

    return Scaffold(
      backgroundColor: Palette.cream,
      resizeToAvoidBottomInset: true,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF8EC), Color(0xFFE6F3FA)],
          ),
        ),
        child: wide
            ? SafeArea(
                child: Row(
                  children: [
                    Expanded(child: hero),
                    SizedBox(
                      width: 460,
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(28),
                          child: form,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : LayoutBuilder(
                builder: (context, c) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: c.maxHeight),
                    child: IntrinsicHeight(
                      child: Column(
                        children: [
                          // The globe takes whatever room the form leaves.
                          Expanded(child: SafeArea(bottom: false, child: hero)),
                          form,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _formCard(bool wide) {
    final radius = wide
        ? BorderRadius.circular(28)
        : const BorderRadius.vertical(top: Radius.circular(32));
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Palette.white,
        borderRadius: radius,
        boxShadow: AppTheme.softShadow(lift: 1.5),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        22,
        24,
        22 + (wide ? 0 : MediaQuery.paddingOf(context).bottom),
      ),
      child: ReadableWidth(
        maxWidth: 440,
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ModeSwitch(
                  signUp: _isSignUp,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() {
                            _isSignUp = v;
                            _error = null;
                          }),
                ),
                const SizedBox(height: 18),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: _isSignUp
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TextFormField(
                            controller: _name,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.givenName],
                            maxLength: AuthInput.maxNameLength,
                            decoration: const InputDecoration(
                              labelText: 'Your name',
                              hintText: 'What should people call you?',
                              prefixIcon: Icon(Icons.badge_rounded),
                              counterText: '',
                            ),
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: const [AutofillHints.email],
                  maxLength: AuthInput.maxEmailLength,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.alternate_email_rounded),
                    counterText: '',
                  ),
                  validator: (v) {
                    final email = AuthInput.email(v ?? '');
                    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
                        ? null
                        : 'Enter a valid email';
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: !_showPassword,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  autofillHints: [_isSignUp ? AutofillHints.newPassword : AutofillHints.password],
                  maxLength: AuthInput.maxPasswordLength,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    helperText: _isSignUp ? 'At least 8 characters' : null,
                    prefixIcon: const Icon(Icons.lock_rounded),
                    counterText: '',
                    suffixIcon: IconButton(
                      tooltip: _showPassword ? 'Hide password' : 'Show password',
                      icon: Icon(_showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded),
                      onPressed: () => setState(() => _showPassword = !_showPassword),
                    ),
                  ),
                  validator: (v) {
                    final length = (v ?? '').length;
                    if (length < AuthInput.minPasswordLength) return 'At least 8 characters';
                    return null;
                  },
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  child: _error == null
                      ? const SizedBox(width: double.infinity)
                      : Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF0EA),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_rounded, color: Palette.peachDeep, size: 20),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
                const SizedBox(height: 18),
                VoxelButton(
                  label: _busy ? 'One moment…' : (_isSignUp ? 'Create my account' : 'Sign in'),
                  onPressed: _busy ? null : _submit,
                ),
                const SizedBox(height: 16),
                const Row(
                  children: [
                    Expanded(child: Divider()),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Text('or', style: TextStyle(color: Palette.inkSoft, fontWeight: FontWeight.w600)),
                    ),
                    Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: VoxelButton(
                        label: 'Google',
                        color: Palette.grayLit,
                        compact: true,
                        onPressed: _busy ? null : () => _social(AuthProvider.google),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: VoxelButton(
                        label: 'Apple',
                        color: Palette.ink,
                        textColor: Palette.white,
                        compact: true,
                        onPressed: _busy ? null : () => _social(AuthProvider.apple),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Voxel Lingo',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -0.5),
          ),
          const SizedBox(height: 2),
          const Text(
            'Learn to speak. Not to read.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Palette.inkSoft, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: compact ? 8 : 24),
          Expanded(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: compact ? 140 : 260),
              child: const SpinningGlobe(),
            ),
          ),
        ],
      ),
    );
  }
}

/// Sign in | Create account, as one soft segmented control.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.signUp, required this.onChanged});

  final bool signUp;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, bool value) {
      final selected = signUp == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          child: GestureDetector(
            onTap: onChanged == null ? null : () => onChanged!(value),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 11),
              decoration: BoxDecoration(
                color: selected ? Palette.white : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                boxShadow: selected ? AppTheme.softShadow(lift: 0.4) : null,
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: selected ? Palette.ink : Palette.inkSoft,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: Palette.gray, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [tab('Sign in', false), tab('Create account', true)]),
    );
  }
}
