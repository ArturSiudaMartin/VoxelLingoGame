import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/user_profile.dart';
import '../../services/auth/auth_service.dart';
import '../../state/session.dart';
import '../../theme/palette.dart';
import '../../widgets/backgrounds/globe_background.dart';
import '../../widgets/readable_text.dart';
import '../../widgets/voxel_ui.dart';

/// Email/password works end to end. The social buttons are present and wired
/// to the same [AuthService] call — they just report that the provider isn't
/// connected yet, which is honest and keeps the layout final.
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
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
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
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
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
    // The rotating globe sits behind the form, showing the countries on offer.
    return GlobeBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              // Both sit on the globe, so they carry their own halo.
              const Center(
                child: ReadableText(
                  'VOXEL LINGO',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const Center(
                child: ReadableText(
                  'Learn to speak. Not to read.',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 22),
              VoxelPanel(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _isSignUp ? 'Create an account' : 'Welcome back',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 14),
                      if (_isSignUp) ...[
                        TextFormField(
                          controller: _name,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(
                            labelText: 'Your name',
                            hintText: 'What should avatars call you?',
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        decoration: const InputDecoration(labelText: 'Email'),
                        validator: (v) => (v == null || !v.contains('@'))
                            ? 'Enter a valid email'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _password,
                        obscureText: true,
                        decoration: const InputDecoration(labelText: 'Password'),
                        validator: (v) => (v == null || v.length < 8)
                            ? 'At least 8 characters'
                            : null,
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Palette.gray,
                            border: Border.all(color: Palette.ink, width: 2),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      VoxelButton(
                        label: _busy
                            ? 'Please wait...'
                            : (_isSignUp ? 'Create account' : 'Sign in'),
                        onPressed: _busy ? null : _submit,
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _isSignUp = !_isSignUp;
                                  _error = null;
                                }),
                        child: Text(
                          _isSignUp
                              ? 'I already have an account'
                              : 'I need an account',
                          style: const TextStyle(
                            color: Palette.ink,
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: VoxelButton(
                      label: 'Google',
                      color: Palette.white,
                      compact: true,
                      onPressed: () => _social(AuthProvider.google),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: VoxelButton(
                      label: 'Apple',
                      color: Palette.ink,
                      textColor: Palette.white,
                      compact: true,
                      onPressed: () => _social(AuthProvider.apple),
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
